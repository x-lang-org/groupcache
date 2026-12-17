/*
Copyright 2012 Google Inc.

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

     http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
*/

// Package groupcache provides a data loading mechanism with caching
// and de-duplication that works across a set of peer processes.
//
// Each data Get first consults its local cache, otherwise delegates
// to the requested key's canonical owner, which then checks its cache
// or finally gets the data.  In the common case, many concurrent
// cache misses across a set of peers for the same key result in just
// one cache fill.

module groupcache

import context
import errors
import math.rand
import strconv
import sync
import sync.atomic
import "github.com/golang/groupcache/groupcachepb" as pb
import "github.com/golang/groupcache/lru"
import "github.com/golang/groupcache/singleflight"

// A Getter loads data for a key.
export interface Getter {
    function get(ctx: context::Context, key: string, dest: Sink) -> Error
}

// A GetterFunc implements Getter with a function.
export type GetterFunc = (ctx: context::Context, key: string, dest: Sink) -> Error

export function (f: GetterFunc).get(ctx: context::Context, key: string, dest: Sink) -> Error {
    return f(ctx, key, dest)
}

let mutable mu: sync::RWMutex
let mutable groups = ({string: &Group})::new()
let mutable init_peer_server_once: sync::Once
let mutable init_peer_server: () -> unit

// GetGroup returns the named group previously created with NewGroup, or
// nil if there's no such group.
export function get_group(name: string) -> &Group {
    mu.r_lock()
    let g = groups[name]
    mu.r_unlock()
    return g
}

// NewGroup creates a coordinated group-aware Getter from a Getter.
//
// The returned Getter tries (but does not guarantee) to run only one
// Get call at once for a given key across an entire set of peer
// processes. Concurrent callers both in the local process and in
// other processes receive copies of the answer once the original Get
// completes.
//
// The group name must be unique for each getter.
export function new_group(name: string, cache_bytes: int64, getter: Getter) -> &Group {
    return new_group_1(name, cache_bytes, getter, nil)
}

// If peers is nil, the peerPicker is called via a sync.Once to initialize it.
function new_group_1(name: string, cache_bytes: int64, getter: Getter, peers: PeerPicker) -> &Group {
    if getter == nil {
        panic("nil Getter")
    }
    mu.lock()
    defer mu.unlock()
    init_peer_server_once.do(call_init_peer_server)
    {
        let (_, dup) = groups[name]
        if dup {
            panic("duplicate registration of group " + name)
        }
    }
    let g = &Group { name_field: name, getter: getter, peers: peers, cache_bytes: cache_bytes, load_group: &singleflight::Group {} }
    {
        let fn = new_group_hook
        if fn != nil {
            fn(g)
        }
    }
    groups[name] = g
    return g
}

// newGroupHook, if non-nil, is called right after a new group is created.
let mutable new_group_hook: (&Group) -> unit

// RegisterNewGroupHook registers a hook that is run each time
// a group is created.
export function register_new_group_hook(fn: (&Group) -> unit) {
    if new_group_hook != nil {
        panic("RegisterNewGroupHook called more than once")
    }
    new_group_hook = fn
}

// RegisterServerStart registers a hook that is run when the first
// group is created.
export function register_server_start(fn: () -> unit) {
    if init_peer_server != nil {
        panic("RegisterServerStart called more than once")
    }
    init_peer_server = fn
}

function call_init_peer_server() {
    if init_peer_server != nil {
        init_peer_server()
    }
}

// A Group is a cache namespace and associated data loaded spread over
// a group of 1 or more machines.
export struct Group {
    name_field: string,
    getter: Getter,
    peers_once: sync::Once,
    peers: PeerPicker,
    cache_bytes: int64,
    main_cache: Cache,
    hot_cache: Cache,
    load_group: FlightGroup,
    _: int32,
    export stats: Stats `json:"Stats"`,
    rand: &rand::Rand,
}

// flightGroup is defined as an interface which flightgroup.Group
// satisfies.  We define this so that we may test with an alternate
// implementation.
interface FlightGroup {
    function do(key: string, fn: () -> (any, Error)) -> (any, Error)
}

// Stats are per-group statistics.
export struct Stats {
    export gets: AtomicInt `json:"Gets"`,
    export cache_hits: AtomicInt `json:"CacheHits"`,
    export peer_loads: AtomicInt `json:"PeerLoads"`,
    export peer_errors: AtomicInt `json:"PeerErrors"`,
    export loads: AtomicInt `json:"Loads"`,
    export loads_deduped: AtomicInt `json:"LoadsDeduped"`,
    export local_loads: AtomicInt `json:"LocalLoads"`,
    export local_load_errs: AtomicInt `json:"LocalLoadErrs"`,
    export server_requests: AtomicInt `json:"ServerRequests"`,
}

// Name returns the name of the group.
export function (g: &Group).name() -> string {
    return g.name_field
}

function (mutable g: &Group).init_peers() {
    if g.peers == nil {
        g.peers = get_peers(g.name_field)
    }
}

export function (g: &Group).get(ctx: context::Context, key: string, dest: Sink) -> Error {
    g.peers_once.do(g.init_peers)
    g.stats.gets.add(1)
    if dest == nil {
        return errors::new("groupcache: nil dest Sink")
    }
    let (mutable value, cache_hit) = g.lookup_cache(key)
    if cache_hit {
        g.stats.cache_hits.add(1)
        return set_sink_view(dest, value)
    }
    let mutable dest_populated = false
    let (_tmp, _tmp_1, err) = g.load(ctx, key, dest)
    value = _tmp
    dest_populated = _tmp_1
    if err != nil {
        return err
    }
    if dest_populated {
        return nil
    }
    return set_sink_view(dest, value)
}

// load loads key either by invoking the getter locally or by sending it to another machine.
function (g: &Group).load(ctx: context::Context, key: string, dest: Sink) -> (ByteView, boolean, Error) {
    let mutable value: ByteView = ByteView {}
    _ = value
    let mutable dest_populated: boolean = false
    _ = dest_populated
    let mutable err: Error = nil
    _ = err
    g.stats.loads.add(1)
    let (viewi, _tmp) = g.load_group.do(key, function() -> (any, Error) {
        {
            let (mutable value_1, cache_hit) = g.lookup_cache(key)
            if cache_hit {
                g.stats.cache_hits.add(1)
                return (value_1, nil)
            }
        }
        g.stats.loads_deduped.add(1)
        let mutable value_2: ByteView = ByteView {}
        let mutable err_1: Error = nil
        {
            let (peer, ok) = g.peers.pick_peer(key)
            if ok {
                (value_2, err_1) = g.get_from_peer(ctx, peer, key)
                if err_1 == nil {
                    g.stats.peer_loads.add(1)
                    return (value_2, nil)
                }
                g.stats.peer_errors.add(1)
            }
        }
        (value_2, err_1) = g.get_locally(ctx, key, dest)
        if err_1 != nil {
            g.stats.local_load_errs.add(1)
            return (nil, err_1)
        }
        g.stats.local_loads.add(1)
        dest_populated = true
        g.populate_cache(key, value_2, &g.main_cache)
        return (value_2, nil)
    })
    err = _tmp
    if err == nil {
        value = assert_as<ByteView>(viewi)
    }
    return (value, dest_populated, err)
}

function (g: &Group).get_locally(ctx: context::Context, key: string, dest: Sink) -> (ByteView, Error) {
    let err = g.getter.get(ctx, key, dest)
    if err != nil {
        return (ByteView {}, err)
    }
    return dest.view()
}

function (g: &Group).get_from_peer(ctx: context::Context, peer: ProtoGetter, key: string) -> (ByteView, Error) {
    let req = &pb::GetRequest { group: &g.name_field, key: &key }
    let res = &pb::GetResponse {}
    let err = peer.get(ctx, req, res)
    if err != nil {
        return (ByteView {}, err)
    }
    let value = ByteView { b: res.value }
    let mutable pop: boolean = false
    if g.rand != nil {
        pop = g.rand.intn(10) == 0
    } else {
        pop = rand::intn(10) == 0
    }
    if pop {
        g.populate_cache(key, value, &g.hot_cache)
    }
    return (value, nil)
}

function (g: &Group).lookup_cache(key: string) -> (ByteView, boolean) {
    let mutable value: ByteView = ByteView {}
    _ = value
    let mutable ok: boolean = false
    _ = ok
    if g.cache_bytes <= 0 {
        return (value, ok)
    }
    (value, ok) = g.main_cache.get_1(key)
    if ok {
        return (value, ok)
    }
    (value, ok) = g.hot_cache.get_1(key)
    return (value, ok)
}

function (g: &Group).populate_cache(key: string, value: ByteView, cache: &Cache) {
    if g.cache_bytes <= 0 {
        return
    }
    cache.add_1(key, value)
    loop {
        let main_bytes = g.main_cache.bytes()
        let hot_bytes = g.hot_cache.bytes()
        if (main_bytes + hot_bytes) <= g.cache_bytes {
            return
        }
        let mutable victim = &g.main_cache
        if hot_bytes > (main_bytes / 8) {
            victim = &g.hot_cache
        }
        victim.remove_oldest()
    }
}

// CacheType represents a type of cache.
export type CacheType = integer

// The MainCache is the cache for items that this peer is the
// owner for.
export const MAIN_CACHE: CacheType = 0 + 1
// The HotCache is the cache for items that seem popular
// enough to replicate to this node, even though it's not the
// owner.
export const HOT_CACHE: CacheType = 1 + 1

// CacheStats returns stats about the provided cache within the group.
export function (g: &Group).cache_stats(which: CacheType) -> CacheStats {
    when which is {
        MAIN_CACHE => {
            return g.main_cache.stats()
        }
        HOT_CACHE => {
            return g.hot_cache.stats()
        }
        _ => {
            return CacheStats {}
        }
    }
}

// cache is a wrapper around an *lru.Cache that adds synchronization,
// makes values always be ByteView, and counts the size of all keys and
// values.
struct Cache {
    mu: sync::RWMutex,
    nbytes: int64,
    lru: &lru::Cache,
    nhit: int64,
    nget: int64,
    nevict: int64,
}

function (c: &Cache).stats() -> CacheStats {
    c.mu.r_lock()
    defer c.mu.r_unlock()
    return CacheStats { bytes: c.nbytes, items: c.items_locked(), gets: c.nget, hits: c.nhit, evictions: c.nevict }
}

function (mutable c: &Cache).add_1(key: string, value: ByteView) {
    c.mu.lock()
    defer c.mu.unlock()
    if c.lru == nil {
        c.lru = &lru::Cache { on_evicted: function(key_1: lru::Key, value_1: any) {
            let val = assert_as<ByteView>(value_1)
            c.nbytes -= (assert_as<string>(key_1).length() as int64) + (val.len() as int64)
            c.nevict += 1
        } }
    }
    c.lru.add(key, value)
    c.nbytes += (key.length() as int64) + (value.len() as int64)
}

function (mutable c: &Cache).get_1(key: string) -> (ByteView, boolean) {
    let mutable value: ByteView = ByteView {}
    let mutable ok: boolean = false
    function() {
        c.mu.lock()
        defer c.mu.unlock()
        c.nget += 1
        if c.lru == nil {
            return
        }
        let (vi, _tmp) = c.lru.get(key)
        ok = _tmp
        if not ok {
            return
        }
        c.nhit += 1
        (value, ok) = (assert_as<ByteView>(vi), true)
        return
    }()
    return (value, ok)
}

function (c: &Cache).remove_oldest() {
    c.mu.lock()
    defer c.mu.unlock()
    if c.lru != nil {
        c.lru.remove_oldest()
    }
}

function (c: &Cache).bytes() -> int64 {
    c.mu.r_lock()
    defer c.mu.r_unlock()
    return c.nbytes
}

function (c: &Cache).items() -> int64 {
    c.mu.r_lock()
    defer c.mu.r_unlock()
    return c.items_locked()
}

function (c: &Cache).items_locked() -> int64 {
    if c.lru == nil {
        return 0
    }
    return (c.lru.len() as int64)
}

// An AtomicInt is an int64 to be accessed atomically.
export type AtomicInt = int64

// Add atomically adds n to i.
export function (i: &AtomicInt).add(n: int64) {
    atomic::add_int64((i as (&int64)), n)
}

// Get atomically gets the value of i.
export function (i: &AtomicInt).get() -> int64 {
    return atomic::load_int64((i as (&int64)))
}

export function (i: &AtomicInt).string() -> string {
    return strconv::format_int(i.get(), 10)
}

// CacheStats are returned by stats accessors on Group.
export struct CacheStats {
    export bytes: int64 `json:"Bytes"`,
    export items: int64 `json:"Items"`,
    export gets: int64 `json:"Gets"`,
    export hits: int64 `json:"Hits"`,
    export evictions: int64 `json:"Evictions"`,
}

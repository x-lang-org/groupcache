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

// Tests for groupcache.

module groupcache

import context
import errors
import fmt
import hash.crc32
import math.rand
import reflect
import sync
import testing
import time
import unsafe
import "github.com/golang/protobuf/proto"
import "github.com/golang/groupcache/groupcachepb" as pb
import "github.com/golang/groupcache/testpb" as testpb

let mutable once: sync::Once
let mutable string_group: Getter
let mutable proto_group: Getter
let mutable stringc = Channel<string>::new()
let dummy_ctx = context::todo()
// cacheFills is the number of times stringGroup or
// protoGroup's Getter have been called. Read using the
// cacheFills function.
let mutable cache_fills: AtomicInt

const STRING_GROUP_NAME = "string-group"
const PROTO_GROUP_NAME = "proto-group"
const TEST_MESSAGE_TYPE = "google3/net/groupcache/go/test_proto.TestMessage"
const FROM_CHAN = "from-chan"
const CACHE_SIZE = 1 << 20

function test_setup() {
    string_group = new_group(STRING_GROUP_NAME, CACHE_SIZE, (function(_: context::Context, mutable key: string, dest: Sink) -> Error {
        if key == FROM_CHAN {
            key = stringc.receive()
        }
        cache_fills.add(1)
        return dest.set_string("ECHO:" + key)
    } as GetterFunc))
    proto_group = new_group(PROTO_GROUP_NAME, CACHE_SIZE, (function(_: context::Context, mutable key_1: string, dest_1: Sink) -> Error {
        if key_1 == FROM_CHAN {
            key_1 = stringc.receive()
        }
        cache_fills.add(1)
        return dest_1.set_proto(&testpb::TestMessage { name: proto::string_val("ECHO:" + key_1), city: proto::string_val("SOME-CITY") })
    } as GetterFunc))
}

// TestGetDupSuppressString tests that a Getter's Get method is only called once with two
// outstanding callers.  This is the string variant.
export function test_get_dup_suppress_string(t: &testing::T) {
    once.do(test_setup)
    let mutable resc = Channel<string>::new(2)
    {
        let mutable i = 0
        while i < 2 {
            concurrently { function() {
                let s: string = ""
                {
                    let err = string_group.get(dummy_ctx, FROM_CHAN, string_sink(&s))
                    if err != nil {
                        resc.send("ERROR:" + err.error())
                        return
                    }
                }
                resc.send(s)
            }() }
            i += 1
        }
    }
    time::sleep(250 * time::MILLISECOND)
    stringc.send("foo")
    {
        let mutable i_1 = 0
        while i_1 < 2 {
            wait race {
                let v = resc.receive() => {
                    if v != "ECHO:foo" {
                        t.errorf("got %q; want %q", v, "ECHO:foo")
                    }
                }
                time::after(5 * time::SECOND).receive() => {
                    t.errorf("timeout waiting on getter #%d of 2", i_1 + 1)
                }
            }
            i_1 += 1
        }
    }
}

// TestGetDupSuppressProto tests that a Getter's Get method is only called once with two
// outstanding callers.  This is the proto variant.
export function test_get_dup_suppress_proto(t: &testing::T) {
    once.do(test_setup)
    let mutable resc = Channel<&testpb::TestMessage>::new(2)
    {
        let mutable i = 0
        while i < 2 {
            concurrently { function() {
                let mutable tm = &testpb::TestMessage {}
                {
                    let err = proto_group.get(dummy_ctx, FROM_CHAN, proto_sink(tm))
                    if err != nil {
                        tm.name = proto::string_val("ERROR:" + err.error())
                    }
                }
                resc.send(tm)
            }() }
            i += 1
        }
    }
    time::sleep(250 * time::MILLISECOND)
    stringc.send("Fluffy")
    let want = &testpb::TestMessage { name: proto::string_val("ECHO:Fluffy"), city: proto::string_val("SOME-CITY") }
    {
        let mutable i_1 = 0
        while i_1 < 2 {
            wait race {
                let v = resc.receive() => {
                    if not reflect::deep_equal(v, want) {
                        t.errorf(" Got: %v\nWant: %v", proto::compact_text_string(v), proto::compact_text_string(want))
                    }
                }
                time::after(5 * time::SECOND).receive() => {
                    t.errorf("timeout waiting on getter #%d of 2", i_1 + 1)
                }
            }
            i_1 += 1
        }
    }
}

function count_fills(f: () -> unit) -> int64 {
    let fills0 = cache_fills.get()
    f()
    return cache_fills.get() - fills0
}

export function test_caching(t: &testing::T) {
    once.do(test_setup)
    let fills = count_fills(function() {
        {
            let mutable i = 0
            while i < 10 {
                let s: string = ""
                {
                    let err = string_group.get(dummy_ctx, "TestCaching-key", string_sink(&s))
                    if err != nil {
                        t.fatal(err)
                    }
                }
                i += 1
            }
        }
    })
    if fills != 1 {
        t.errorf("expected 1 cache fill; got %d", fills)
    }
}

export function test_cache_eviction(t: &testing::T) {
    once.do(test_setup)
    let test_key = "TestCacheEviction-key"
    let get_test_key = function() {
        let res: string = ""
        {
            let mutable i = 0
            while i < 10 {
                {
                    let err = string_group.get(dummy_ctx, test_key, string_sink(&res))
                    if err != nil {
                        t.fatal(err)
                    }
                }
                i += 1
            }
        }
    }
    let mutable fills = count_fills(get_test_key)
    if fills != 1 {
        t.fatalf("expected 1 cache fill; got %d", fills)
    }
    let g = assert_as<&Group>(string_group)
    let evict0 = g.main_cache.nevict
    let mutable bytes_flooded: int64 = 0
    while bytes_flooded < (CACHE_SIZE + 1024) {
        let res_1: string = ""
        let key = fmt::sprintf("dummy-key-%d", bytes_flooded)
        string_group.get(dummy_ctx, key, string_sink(&res_1))
        bytes_flooded += ((key.length() + res_1.length()) as int64)
    }
    let evicts = g.main_cache.nevict - evict0
    if evicts <= 0 {
        t.errorf("evicts = %v; want more than 0", evicts)
    }
    fills = count_fills(get_test_key)
    if fills != 1 {
        t.fatalf("expected 1 cache fill after cache trashing; got %d", fills)
    }
}

struct FakePeer {
    hits: integer,
    fail: boolean,
}

export function (mutable p: &FakePeer).get(_: context::Context, in: &pb::GetRequest, mutable out: &pb::GetResponse) -> Error {
    p.hits += 1
    if p.fail {
        return errors::new("simulated error from peer")
    }
    out.value = (("got:" + in.get_key()) as [byte])
    return nil
}

type FakePeers = [ProtoGetter]

export function (p: FakePeers).pick_peer(key: string) -> (ProtoGetter, boolean) {
    if p.length() == 0 {
        return (nil, false)
    }
    let n = crc32::checksum((key as [byte]), crc32::ieee_table) % (p.length() as uint32)
    return (p[n], p[n] != nil)
}

// TestPeers tests that peers (virtual, in-process) are hit, and how much.
export function test_peers(t: &testing::T) {
    once.do(test_setup)
    let mutable peer0 = &FakePeer {}
    let peer1 = &FakePeer {}
    let peer2 = &FakePeer {}
    let mutable peer_list = (([ProtoGetter]) { peer0, peer1, peer2, nil } as FakePeers)
    const CACHE_SIZE_1 = 0
    let mutable local_hits = 0
    let getter = function(_: context::Context, key: string, dest: Sink) -> Error {
        local_hits += 1
        return dest.set_string("got:" + key)
    }
    let mutable test_group = new_group_1("TestPeers-group", CACHE_SIZE_1, (getter as GetterFunc), peer_list)
    test_group.rand = rand::new(rand::new_source(123))
    let run = function(name: string, n: integer, want_summary: string) {
        local_hits = 0
        for p in ([&FakePeer]) { peer0, peer1, peer2 } {
            p.hits = 0
        }
        {
            let mutable i = 0
            while i < n {
                let key_1 = fmt::sprintf("key-%d", i)
                let want = "got:" + key_1
                let got: string = ""
                let err = test_group.get(dummy_ctx, key_1, string_sink(&got))
                if err != nil {
                    t.errorf("%s: error on key %q: %v", name, key_1, err)
                    i += 1
                    continue
                }
                if got != want {
                    t.errorf("%s: for key %q, got %q; want %q", name, key_1, got, want)
                }
                i += 1
            }
        }
        let summary = function() -> string {
            return fmt::sprintf("localHits = %d, peers = %d %d %d", local_hits, peer0.hits, peer1.hits, peer2.hits)
        }
        {
            let got_1 = summary()
            if got_1 != want_summary {
                t.errorf("%s: got %q; want %q", name, got_1, want_summary)
            }
        }
    }
    let reset_cache_size = function(max_bytes: int64) {
        let mutable g = test_group
        g.cache_bytes = max_bytes
        g.main_cache = Cache {}
        g.hot_cache = Cache {}
    }
    reset_cache_size(1 << 20)
    run("base", 200, "localHits = 49, peers = 51 49 51")
    run("cached_base", 200, "localHits = 0, peers = 49 47 48")
    reset_cache_size(0)
    peer_list[0] = nil
    run("one_peer_down", 200, "localHits = 100, peers = 0 49 51")
    peer_list[0] = peer0
    peer0.fail = true
    run("peer0_failing", 200, "localHits = 100, peers = 51 49 51")
}

export function test_truncating_byte_slice_target(t: &testing::T) {
    let buf: [byte; 100] = ([byte; 100])::zero()
    let mutable s = buf[..]
    {
        let err = string_group.get(dummy_ctx, "short", truncating_byte_slice_sink(&s))
        if err != nil {
            t.fatal(err)
        }
    }
    {
        let want = "ECHO:short"
        if (s as string) != want {
            t.errorf("short key got %q; want %q", s, want)
        }
    }
    s = buf[..<6]
    {
        let err_1 = string_group.get(dummy_ctx, "truncated", truncating_byte_slice_sink(&s))
        if err_1 != nil {
            t.fatal(err_1)
        }
    }
    {
        let want_1 = "ECHO:t"
        if (s as string) != want_1 {
            t.errorf("truncated key got %q; want %q", s, want_1)
        }
    }
}

export function test_allocating_byte_slice_target(t: &testing::T) {
    let dst: [byte] = nil
    let sink = allocating_byte_slice_sink(&dst)
    let in_bytes = ("some bytes" as [byte])
    sink.set_bytes(in_bytes)
    {
        let want = "some bytes"
        if (dst as string) != want {
            t.errorf("SetBytes resulted in %q; want %q", dst, want)
        }
    }
    let (v, err) = sink.view()
    if err != nil {
        t.fatalf("view after SetBytes failed: %v", err)
    }
    if &in_bytes[0] == &dst[0] {
        t.error("inBytes and dst share memory")
    }
    if &in_bytes[0] == &v.b[0] {
        t.error("inBytes and view share memory")
    }
    if &dst[0] == &v.b[0] {
        t.error("dst and view share memory")
    }
}

// orderedFlightGroup allows the caller to force the schedule of when
// orig.Do will be called.  This is useful to serialize calls such
// that singleflight cannot dedup them.
struct OrderedFlightGroup {
    mu: sync::Mutex,
    stage1: Channel<boolean>,
    stage2: Channel<boolean>,
    orig: FlightGroup,
}

export function (g: &OrderedFlightGroup).do(key: string, fn: () -> (any, Error)) -> (any, Error) {
    g.stage1.receive()
    g.stage2.receive()
    g.mu.lock()
    defer g.mu.unlock()
    return g.orig.do(key, fn)
}

// TestNoDedup tests invariants on the cache size when singleflight is
// unable to dedup calls.
export function test_no_dedup(t: &testing::T) {
    const TESTKEY = "testkey"
    const TESTVAL = "testval"
    let mutable g = new_group_1("testgroup", 1024, (function(_: context::Context, key: string, dest: Sink) -> Error {
        return dest.set_string(TESTVAL)
    } as GetterFunc), nil)
    let mutable ordered_group = &OrderedFlightGroup { stage1: Channel<boolean>::new(), stage2: Channel<boolean>::new(), orig: g.load_group }
    g.load_group = ordered_group
    let mutable resc = Channel<string>::new(2)
    {
        let mutable i = 0
        while i < 2 {
            concurrently { function() {
                let s: string = ""
                {
                    let err = g.get(dummy_ctx, TESTKEY, string_sink(&s))
                    if err != nil {
                        resc.send("ERROR:" + err.error())
                        return
                    }
                }
                resc.send(s)
            }() }
            i += 1
        }
    }
    ordered_group.stage1.send(true)
    ordered_group.stage1.send(true)
    ordered_group.stage2.send(true)
    ordered_group.stage2.send(true)
    {
        let mutable i_1 = 0
        while i_1 < 2 {
            {
                let s_1 = resc.receive()
                if s_1 != TESTVAL {
                    t.errorf("result is %s want %s", s_1, TESTVAL)
                }
            }
            i_1 += 1
        }
    }
    const WANT_ITEMS = 1
    if g.main_cache.items() != WANT_ITEMS {
        t.errorf("mainCache has %d items, want %d", g.main_cache.items(), WANT_ITEMS)
    }
    const WANT_BYTES = ((TESTKEY.length() + TESTVAL.length()) as int64)
    if g.main_cache.nbytes != WANT_BYTES {
        t.errorf("cache has %d bytes, want %d", g.main_cache.nbytes, WANT_BYTES)
    }
}

export function test_group_stats_alignment(t: &testing::T) {
    let g: Group = Group {}
    let off = unsafe::offsetof(g.stats)
    if (off % 8) != 0 {
        t.fatal("Stats structure is not 8-byte aligned.")
    }
}

/*
Copyright 2013 Google Inc.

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

module groupcache

import bytes
import context
import fmt
import io
import net.http
import net.url
import strings
import sync
import "github.com/golang/groupcache/consistenthash"
import "github.com/golang/groupcache/groupcachepb" as pb
import "github.com/golang/protobuf/proto"

const DEFAULT_BASE_PATH = "/_groupcache/"

const DEFAULT_REPLICAS = 50

// HTTPPool implements PeerPicker for a pool of HTTP peers.
export struct HTTPPool {
    export context: (&http::Request) -> context::Context `json:"Context"`,
    export transport: (context::Context) -> http::RoundTripper `json:"Transport"`,
    self: string,
    opts: HTTPPoolOptions,
    mu: sync::Mutex,
    peers: &consistenthash::Map,
    http_getters: {string: &HttpGetter},
}

// HTTPPoolOptions are the configurations of a HTTPPool.
export struct HTTPPoolOptions {
    export base_path: string `json:"BasePath"`,
    export replicas: integer `json:"Replicas"`,
    export hash_fn: consistenthash::Hash `json:"HashFn"`,
}

// NewHTTPPool initializes an HTTP pool of peers, and registers itself as a PeerPicker.
// For convenience, it also registers itself as an http.Handler with http.DefaultServeMux.
// The self argument should be a valid base URL that points to the current server,
// for example "http://example.net:8000".
export function new_http_pool(self: string) -> &HTTPPool {
    let p = new_http_pool_opts(self, nil)
    http::handle(p.opts.base_path, p)
    return p
}

let mutable http_pool_made: boolean

// NewHTTPPoolOpts initializes an HTTP pool of peers with the given options.
// Unlike NewHTTPPool, this function does not register the created pool as an HTTP handler.
// The returned *HTTPPool implements http.Handler and must be registered using http.Handle.
export function new_http_pool_opts(self: string, o: &HTTPPoolOptions) -> &HTTPPool {
    if http_pool_made {
        panic("groupcache: NewHTTPPool must be called only once")
    }
    http_pool_made = true
    let mutable p = &HTTPPool { self: self, http_getters: ({string: &HttpGetter})::new() }
    if o != nil {
        p.opts = *o
    }
    if p.opts.base_path == "" {
        p.opts.base_path = DEFAULT_BASE_PATH
    }
    if p.opts.replicas == 0 {
        p.opts.replicas = DEFAULT_REPLICAS
    }
    p.peers = consistenthash::new(p.opts.replicas, p.opts.hash_fn)
    register_peer_picker(function() -> PeerPicker {
        return p
    })
    return p
}

// Set updates the pool's list of peers.
// Each peer value should be a valid base URL,
// for example "http://example.net:8000".
export function (mutable p: &HTTPPool).set(peers: [string]...) {
    p.mu.lock()
    defer p.mu.unlock()
    p.peers = consistenthash::new(p.opts.replicas, p.opts.hash_fn)
    p.peers.add(peers...)
    p.http_getters = ({string: &HttpGetter})::new()
    for peer in peers {
        p.http_getters[peer] = &HttpGetter { transport: p.transport, base_url: peer + p.opts.base_path }
    }
}

export function (p: &HTTPPool).pick_peer(key: string) -> (ProtoGetter, boolean) {
    p.mu.lock()
    defer p.mu.unlock()
    if p.peers.is_empty() {
        return (nil, false)
    }
    {
        let peer = p.peers.get(key)
        if peer != p.self {
            return (p.http_getters[peer], true)
        }
    }
    return (nil, false)
}

export function (p: &HTTPPool).serve_http(w: http::ResponseWriter, r: &http::Request) {
    if not strings::has_prefix(r.url.path, p.opts.base_path) {
        panic("HTTPPool serving unexpected path: " + r.url.path)
    }
    let parts = strings::split_n(r.url.path[p.opts.base_path.length()..], "/", 2)
    if parts.length() != 2 {
        http::error_val(w, "bad request", http::STATUS_BAD_REQUEST)
        return
    }
    let group_name = parts[0]
    let key = parts[1]
    let group = get_group(group_name)
    if group == nil {
        http::error_val(w, "no such group: " + group_name, http::STATUS_NOT_FOUND)
        return
    }
    let mutable ctx: context::Context = nil
    if p.context != nil {
        ctx = p.context(r)
    } else {
        ctx = r.context()
    }
    group.stats.server_requests.add(1)
    let value: [byte] = nil
    let mutable err = group.get(ctx, key, allocating_byte_slice_sink(&value))
    if err != nil {
        http::error_val(w, err.error(), http::STATUS_INTERNAL_SERVER_ERROR)
        return
    }
    let (body, _tmp) = proto::marshal(&pb::GetResponse { value: value })
    err = _tmp
    if err != nil {
        http::error_val(w, err.error(), http::STATUS_INTERNAL_SERVER_ERROR)
        return
    }
    w.header().set("Content-Type", "application/x-protobuf")
    w.write(body)
}

struct HttpGetter {
    transport: (context::Context) -> http::RoundTripper,
    base_url: string,
}

let buffer_pool = sync::Pool { new: function() -> any {
    return &bytes::Buffer {}
} }

export function (h: &HttpGetter).get(ctx: context::Context, in: &pb::GetRequest, out: &pb::GetResponse) -> Error {
    let u = fmt::sprintf("%v%v/%v", h.base_url, url::query_escape(in.get_group()), url::query_escape(in.get_key()))
    let (mutable req, mutable err) = http::new_request("GET", u, nil)
    if err != nil {
        return err
    }
    req = req.with_context(ctx)
    let mutable tr = http::default_transport
    if h.transport != nil {
        tr = h.transport(ctx)
    }
    let (res, _tmp) = tr.round_trip(req)
    err = _tmp
    if err != nil {
        return err
    }
    defer res.body.close()
    if res.status_code != http::STATUS_OK {
        return fmt::errorf("server returned: %v", res.status)
    }
    let b = assert_as<&bytes::Buffer>(buffer_pool.get())
    b.reset()
    defer buffer_pool.put(b)
    (_, err) = io::copy(b, res.body)
    if err != nil {
        return fmt::errorf("reading response body: %v", err)
    }
    err = proto::unmarshal(b.bytes(), out)
    if err != nil {
        return fmt::errorf("decoding response body: %v", err)
    }
    return nil
}

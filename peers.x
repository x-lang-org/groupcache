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

// peers.go defines how processes find and communicate with their peers.

module groupcache

import context
import "github.com/golang/groupcache/groupcachepb" as pb

// Context is an alias to context.Context for backwards compatibility purposes.
export alias Context = context::Context

// ProtoGetter is the interface that must be implemented by a peer.
export interface ProtoGetter {
    function get(ctx: context::Context, in: &pb::GetRequest, out: &pb::GetResponse) -> Error
}

// PeerPicker is the interface that must be implemented to locate
// the peer that owns a specific key.
export interface PeerPicker {
    function pick_peer(key: string) -> (ProtoGetter, boolean)
}

// NoPeers is an implementation of PeerPicker that never finds a peer.
export struct NoPeers {
}

export function (self_recv: NoPeers).pick_peer(key: string) -> (ProtoGetter, boolean) {
    return (nil, false)
}

let mutable port_picker: (group_name: string) -> PeerPicker

// RegisterPeerPicker registers the peer initialization function.
// It is called once, when the first group is created.
// Either RegisterPeerPicker or RegisterPerGroupPeerPicker should be
// called exactly once, but not both.
export function register_peer_picker(fn: () -> PeerPicker) {
    if port_picker != nil {
        panic("RegisterPeerPicker called more than once")
    }
    port_picker = function(_: string) -> PeerPicker {
        return fn()
    }
}

// RegisterPerGroupPeerPicker registers the peer initialization function,
// which takes the groupName, to be used in choosing a PeerPicker.
// It is called once, when the first group is created.
// Either RegisterPeerPicker or RegisterPerGroupPeerPicker should be
// called exactly once, but not both.
export function register_per_group_peer_picker(fn: (group_name: string) -> PeerPicker) {
    if port_picker != nil {
        panic("RegisterPeerPicker called more than once")
    }
    port_picker = fn
}

function get_peers(group_name: string) -> PeerPicker {
    if port_picker == nil {
        return NoPeers {}
    }
    let mutable pk = port_picker(group_name)
    if pk == nil {
        pk = NoPeers {}
    }
    return pk
}

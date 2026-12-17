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

// Package consistenthash provides an implementation of a ring hash.

module consistenthash

import hash.crc32
import sort
import strconv

export type Hash = (data: [byte]) -> uint32

export struct Map {
    hash: Hash,
    replicas: integer,
    keys: [integer],
    hash_map: {integer: string},
}

export function new(replicas: integer, fn: Hash) -> &Map {
    let mutable m = &Map { replicas: replicas, hash: fn, hash_map: ({integer: string})::new() }
    if m.hash == nil {
        m.hash = crc32::checksum_ieee
    }
    return m
}

// IsEmpty returns true if there are no items available.
export function (m: &Map).is_empty() -> boolean {
    return m.keys.length() == 0
}

// Add adds some keys to the hash.
export function (mutable m: &Map).add(keys: [string]...) {
    for key in keys {
        {
            let mutable i = 0
            while i < m.replicas {
                let hash = (m.hash(((strconv::itoa(i) + key) as [byte])) as integer)
                m.keys = m.keys.appending(hash)
                m.hash_map[hash] = key
                i += 1
            }
        }
    }
    sort::ints(m.keys)
}

// Get gets the closest item in the hash to the provided key.
export function (m: &Map).get(key: string) -> string {
    if m.is_empty() {
        return ""
    }
    let hash = (m.hash((key as [byte])) as integer)
    let mutable idx = sort::search(m.keys.length(), function(i: integer) -> boolean {
        return m.keys[i] >= hash
    })
    if idx == m.keys.length() {
        idx = 0
    }
    return m.hash_map[m.keys[idx]]
}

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

module lru

import fmt
import testing

struct SimpleStruct {
    private integer,
    private string,
}

struct ComplexStruct {
    private integer,
    private SimpleStruct,
}

let get_tests = ([struct { name: string, key_to_add: any, key_to_get: any, expected_ok: boolean }]) { struct { name: string, key_to_add: any, key_to_get: any, expected_ok: boolean } { name: "string_hit", key_to_add: "myKey", key_to_get: "myKey", expected_ok: true }, struct { name: string, key_to_add: any, key_to_get: any, expected_ok: boolean } { name: "string_miss", key_to_add: "myKey", key_to_get: "nonsense", expected_ok: false }, struct { name: string, key_to_add: any, key_to_get: any, expected_ok: boolean } { name: "simple_struct_hit", key_to_add: SimpleStruct { int: 1, string: "two" }, key_to_get: SimpleStruct { int: 1, string: "two" }, expected_ok: true }, struct { name: string, key_to_add: any, key_to_get: any, expected_ok: boolean } { name: "simple_struct_miss", key_to_add: SimpleStruct { int: 1, string: "two" }, key_to_get: SimpleStruct { int: 0, string: "noway" }, expected_ok: false }, struct { name: string, key_to_add: any, key_to_get: any, expected_ok: boolean } { name: "complex_struct_hit", key_to_add: ComplexStruct { int: 1, SimpleStruct: SimpleStruct { int: 2, string: "three" } }, key_to_get: ComplexStruct { int: 1, SimpleStruct: SimpleStruct { int: 2, string: "three" } }, expected_ok: true } }

export function test_get(t: &testing::T) {
    for tt in get_tests {
        let lru = new(0)
        lru.add(tt.key_to_add, 1234)
        let (val, ok) = lru.get(tt.key_to_get)
        if ok != tt.expected_ok {
            t.fatalf("%s: cache hit = %v; want %v", tt.name, ok, not ok)
        } else if ok and (val != 1234) {
            t.fatalf("%s expected get to return 1234 but got %v", tt.name, val)
        }
    }
}

export function test_remove(t: &testing::T) {
    let lru = new(0)
    lru.add("myKey", 1234)
    {
        let (val, ok) = lru.get("myKey")
        if not ok {
            t.fatal("TestRemove returned no match")
        } else if val != 1234 {
            t.fatalf("TestRemove failed.  Expected %d, got %v", 1234, val)
        }
    }
    lru.remove("myKey")
    {
        let (_, ok_1) = lru.get("myKey")
        if ok_1 {
            t.fatal("TestRemove returned a removed entry")
        }
    }
}

export function test_evict(t: &testing::T) {
    let mutable evicted_keys = ([Key])::with_length(0)
    let on_evicted_fun = function(key: Key, value: any) {
        evicted_keys = evicted_keys.appending(key)
    }
    let mutable lru = new(20)
    lru.on_evicted = on_evicted_fun
    {
        let mutable i = 0
        while i < 22 {
            lru.add(fmt::sprintf("myKey%d", i), 1234)
            i += 1
        }
    }
    if evicted_keys.length() != 2 {
        t.fatalf("got %d evicted keys; want 2", evicted_keys.length())
    }
    if evicted_keys[0] != ("myKey0" as Key) {
        t.fatalf("got %v in first evicted key; want %s", evicted_keys[0], "myKey0")
    }
    if evicted_keys[1] != ("myKey1" as Key) {
        t.fatalf("got %v in second evicted key; want %s", evicted_keys[1], "myKey1")
    }
}

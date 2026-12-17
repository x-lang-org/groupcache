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

module consistenthash

import fmt
import strconv
import testing

export function test_hashing(t: &testing::T) {
    let hash = new(3, function(key: [byte]) -> uint32 {
        let (i, err) = strconv::atoi((key as string))
        if err != nil {
            panic(err)
        }
        return (i as uint32)
    })
    hash.add("6", "4", "2")
    let mutable test_cases = ({string: string}) { "2": "2", "11": "2", "23": "4", "27": "2" }
    for (k, v) in test_cases {
        if hash.get(k) != v {
            t.errorf("Asking for %s, should have yielded %s", k, v)
        }
    }
    hash.add("8")
    test_cases["27"] = "8"
    for (k_1, v_1) in test_cases {
        if hash.get(k_1) != v_1 {
            t.errorf("Asking for %s, should have yielded %s", k_1, v_1)
        }
    }
}

export function test_consistency(t: &testing::T) {
    let hash1 = new(1, nil)
    let hash2 = new(1, nil)
    hash1.add("Bill", "Bob", "Bonny")
    hash2.add("Bob", "Bonny", "Bill")
    if hash1.get("Ben") != hash2.get("Ben") {
        t.errorf("Fetching 'Ben' from both hashes should be the same")
    }
    hash2.add("Becky", "Ben", "Bobby")
    if (hash1.get("Ben") != hash2.get("Ben")) or (hash1.get("Bob") != hash2.get("Bob")) or (hash1.get("Bonny") != hash2.get("Bonny")) {
        t.errorf("Direct matches should always return the same entry")
    }
}

export function benchmark_get8(b: &testing::B) {
    benchmark_get(b, 8)
}

export function benchmark_get32(b: &testing::B) {
    benchmark_get(b, 32)
}

export function benchmark_get128(b: &testing::B) {
    benchmark_get(b, 128)
}

export function benchmark_get512(b: &testing::B) {
    benchmark_get(b, 512)
}

function benchmark_get(b: &testing::B, shards: integer) {
    let hash = new(50, nil)
    let mutable buckets: [string] = nil
    {
        let mutable i = 0
        while i < shards {
            buckets = buckets.appending(fmt::sprintf("shard-%d", i))
            i += 1
        }
    }
    hash.add(buckets...)
    b.reset_timer()
    {
        let mutable i_1 = 0
        while i_1 < b.n {
            hash.get(buckets[i_1 & (shards - 1)])
            i_1 += 1
        }
    }
}

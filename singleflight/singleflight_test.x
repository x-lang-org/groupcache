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

module singleflight

import errors
import fmt
import sync
import sync.atomic
import testing
import time

export function test_do(t: &testing::T) {
    let g: Group = Group {}
    let (v, err) = g.do("key", function() -> (any, Error) {
        return ("bar", nil)
    })
    {
        let (got, want) = (fmt::sprintf("%v (%T)", v, v), "bar (string)")
        if got != want {
            t.errorf("Do = %v; want %v", got, want)
        }
    }
    if err != nil {
        t.errorf("Do error = %v", err)
    }
}

export function test_do_err(t: &testing::T) {
    let g: Group = Group {}
    let some_err = errors::new("some error")
    let (v, err) = g.do("key", function() -> (any, Error) {
        return (nil, some_err)
    })
    if err != some_err {
        t.errorf("Do error = %v; want someErr", err)
    }
    if v != nil {
        t.errorf("unexpected non-nil value %#v", v)
    }
}

export function test_do_dup_suppress(t: &testing::T) {
    let g: Group = Group {}
    let mutable c = Channel<string>::new()
    let calls: int32 = 0
    let fn = function() -> (any, Error) {
        atomic::add_int32(&calls, 1)
        return (c.receive(), nil)
    }
    const N = 10
    let wg: sync::WaitGroup = sync::WaitGroup {}
    {
        let mutable i = 0
        while i < N {
            wg.add(1)
            concurrently { function() {
                let (v, err) = g.do("key", fn)
                if err != nil {
                    t.errorf("Do error: %v", err)
                }
                if assert_as<string>(v) != "bar" {
                    t.errorf("got %q; want %q", v, "bar")
                }
                wg.done()
            }() }
            i += 1
        }
    }
    time::sleep(100 * time::MILLISECOND)
    c.send("bar")
    wg.wait()
    {
        let got = atomic::load_int32(&calls)
        if got != 1 {
            t.errorf("number of calls = %d; want 1", got)
        }
    }
}

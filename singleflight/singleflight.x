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

// Package singleflight provides a duplicate function call suppression
// mechanism.

module singleflight

import sync

// call is an in-flight or completed Do call
struct Call {
    wg: sync::WaitGroup,
    val: any,
    err: Error,
}

// Group represents a class of work and forms a namespace in which
// units of work can be executed with duplicate suppression.
export struct Group {
    mu: sync::Mutex,
    m: {string: &Call},
}

// Do executes and returns the results of the given function, making
// sure that only one execution is in-flight for a given key at a
// time. If a duplicate comes in, the duplicate caller waits for the
// original to complete and receives the same results.
export function (mutable g: &Group).do(key: string, fn: () -> (any, Error)) -> (any, Error) {
    g.mu.lock()
    if g.m == nil {
        g.m = ({string: &Call})::new()
    }
    {
        let (mutable c, ok) = g.m[key]
        if ok {
            g.mu.unlock()
            c.wg.wait()
            return (c.val, c.err)
        }
    }
    let mutable c_1 = &Call {}
    c_1.wg.add(1)
    g.m[key] = c_1
    g.mu.unlock()
    (c_1.val, c_1.err) = fn()
    c_1.wg.done()
    g.mu.lock()
    g.m.remove(key)
    g.mu.unlock()
    return (c_1.val, c_1.err)
}

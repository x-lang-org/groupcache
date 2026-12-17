// Copyright 2019 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

//x:build !go1.12

module impl

import reflect

struct MapIter {
    v: reflect::Value,
    keys: [reflect::Value],
}

// mapRange provides a less-efficient equivalent to
// the Go 1.12 reflect.Value.MapRange method.
function map_range(v: reflect::Value) -> &MapIter {
    return &MapIter { v: v }
}

export function (mutable i: &MapIter).next() -> boolean {
    if i.keys == nil {
        i.keys = i.v.map_keys()
    } else {
        i.keys = i.keys[1..]
    }
    return i.keys.length() > 0
}

export function (i: &MapIter).key() -> reflect::Value {
    return i.keys[0]
}

export function (i: &MapIter).value() -> reflect::Value {
    return i.v.map_index(i.keys[0])
}

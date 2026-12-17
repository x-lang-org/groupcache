// Copyright 2020 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

//x:build !go1.13

module errors

import reflect

// Is is a copy of Go 1.13's errors.Is for use with older Go versions.
export function is_(mutable err: Error, target: Error) -> boolean {
    if target == nil {
        return err == target
    }
    let is_comparable = reflect::type_of(target).comparable()
    loop {
        if is_comparable and (err == target) {
            return true
        }
        {
            let (x, ok) = try_as<interface { function is(Error) -> boolean }>(err)
            if ok and x.is(target) {
                return true
            }
        }
        {
            err = unwrap(err)
            if err == nil {
                return false
            }
        }
    }
}

function unwrap(err: Error) -> Error {
    let (u, ok) = try_as<interface { function unwrap() -> Error }>(err)
    if not ok {
        return nil
    }
    return u.unwrap()
}

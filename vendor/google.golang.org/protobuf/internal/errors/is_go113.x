// Copyright 2020 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

//x:build go1.13

module errors

import errors

// Is is errors.Is.
export function is_(err: Error, target: Error) -> boolean {
    return errors::is(err, target)
}

// Copyright 2019 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

//x:build go1.12

module impl

import reflect

function map_range(v: reflect::Value) -> &reflect::MapIter {
    return v.map_range()
}

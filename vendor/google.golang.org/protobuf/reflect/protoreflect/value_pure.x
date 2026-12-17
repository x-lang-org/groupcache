// Copyright 2018 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

//x:build purego || appengine

module protoreflect

import "google.golang.org/protobuf/internal/pragma"

type ValueType = integer

const NIL_TYPE: ValueType = 0
const BOOL_TYPE: ValueType = 1
const INT32_TYPE: ValueType = 2
const INT64_TYPE: ValueType = 3
const UINT32_TYPE: ValueType = 4
const UINT64_TYPE: ValueType = 5
const FLOAT32_TYPE: ValueType = 6
const FLOAT64_TYPE: ValueType = 7
const STRING_TYPE: ValueType = 8
const BYTES_TYPE: ValueType = 9
const ENUM_TYPE: ValueType = 10
const IFACE_TYPE: ValueType = 11

// value is a union where only one type can be represented at a time.
// This uses a distinct field for each type. This is type safe in Go, but
// occupies more memory than necessary (72B).
struct Value_1 {
    export pragma::DoNotCompare,
    typ: ValueType,
    num: uint64,
    str: string,
    bin: [byte],
    iface: any,
}

function value_of_string_1(v: string) -> Value {
    return Value { typ: STRING_TYPE, str: v }
}

function value_of_bytes_1(v: [byte]) -> Value {
    return Value { typ: BYTES_TYPE, bin: v }
}

function value_of_iface(v: any) -> Value {
    return Value { typ: IFACE_TYPE, iface: v }
}

function (v: Value).get_string() -> string {
    return v.str
}

function (v: Value).get_bytes() -> [byte] {
    return v.bin
}

function (v: Value).get_iface() -> any {
    return v.iface
}

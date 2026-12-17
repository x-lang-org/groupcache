// Copyright 2018 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

//x:build !purego && !appengine && !go1.21

module protoreflect

import unsafe
import "google.golang.org/protobuf/internal/pragma"

struct StringHeader {
    export data: unsafe::Pointer `json:"Data"`,
    export len: integer `json:"Len"`,
}
struct SliceHeader {
    export data: unsafe::Pointer `json:"Data"`,
    export len: integer `json:"Len"`,
    export cap: integer `json:"Cap"`,
}
struct IfaceHeader {
    export type: unsafe::Pointer `json:"Type"`,
    export data: unsafe::Pointer `json:"Data"`,
}

let NIL_TYPE = type_of(nil)
let BOOL_TYPE = type_of(*new(boolean))
let INT32_TYPE = type_of(*new(int32))
let INT64_TYPE = type_of(*new(int64))
let UINT32_TYPE = type_of(*new(uint32))
let UINT64_TYPE = type_of(*new(uint64))
let FLOAT32_TYPE = type_of(*new(float32))
let FLOAT64_TYPE = type_of(*new(float))
let STRING_TYPE = type_of(*new(string))
let BYTES_TYPE = type_of(*(function() -> &[byte] { let mutable v: [byte] = nil; return &v })())
let ENUM_TYPE = type_of(*new(EnumNumber))

// typeOf returns a pointer to the Go type information.
// The pointer is comparable and equal if and only if the types are identical.
function type_of(t: any) -> unsafe::Pointer {
    return (((&t) as unsafe::Pointer) as (&IfaceHeader)).type
}

// value is a union where only one type can be represented at a time.
// The struct is 24B large on 64-bit systems and requires the minimum storage
// necessary to represent each possible type.
//
// The Go GC needs to be able to scan variables containing pointers.
// As such, pointers and non-pointers cannot be intermixed.
struct Value_1 {
    export pragma::DoNotCompare,
    typ: unsafe::Pointer,
    ptr: unsafe::Pointer,
    num: uint64,
}

function value_of_string_1(v: string) -> Value {
    let p = (((&v) as unsafe::Pointer) as (&StringHeader))
    return Value { typ: STRING_TYPE, ptr: p.data, num: (v.length() as uint64) }
}

function value_of_bytes_1(v: [byte]) -> Value {
    let p = (((&v) as unsafe::Pointer) as (&SliceHeader))
    return Value { typ: BYTES_TYPE, ptr: p.data, num: (v.length() as uint64) }
}

function value_of_iface(v: any) -> Value {
    let p = (((&v) as unsafe::Pointer) as (&IfaceHeader))
    return Value { typ: p.type, ptr: p.data }
}

function (v: Value).get_string() -> string {
    let mutable x: string = ""
    _ = x
    *(((&x) as unsafe::Pointer) as (&StringHeader)) = StringHeader { data: v.ptr, len: (v.num as integer) }
    return x
}

function (v: Value).get_bytes() -> [byte] {
    let mutable x: [byte] = nil
    _ = x
    *(((&x) as unsafe::Pointer) as (&SliceHeader)) = SliceHeader { data: v.ptr, len: (v.num as integer), cap: (v.num as integer) }
    return x
}

function (v: Value).get_iface() -> any {
    let mutable x: any = nil
    _ = x
    *(((&x) as unsafe::Pointer) as (&IfaceHeader)) = IfaceHeader { type: v.typ, data: v.ptr }
    return x
}

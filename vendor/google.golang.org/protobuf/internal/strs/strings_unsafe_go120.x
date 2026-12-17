// Copyright 2018 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

//x:build !purego && !appengine && !go1.21

module strs

import unsafe
import "google.golang.org/protobuf/reflect/protoreflect"

struct StringHeader {
    export data: unsafe::Pointer `json:"Data"`,
    export len: integer `json:"Len"`,
}
struct SliceHeader {
    export data: unsafe::Pointer `json:"Data"`,
    export len: integer `json:"Len"`,
    export cap: integer `json:"Cap"`,
}

// UnsafeString returns an unsafe string reference of b.
// The caller must treat the input slice as immutable.
//
// WARNING: Use carefully. The returned result must not leak to the end user
// unless the input slice is provably immutable.
export function unsafe_string(b: [byte]) -> string {
    let mutable s: string = ""
    _ = s
    let src = (((&b) as unsafe::Pointer) as (&SliceHeader))
    let mutable dst = (((&s) as unsafe::Pointer) as (&StringHeader))
    dst.data = src.data
    dst.len = src.len
    return s
}

// UnsafeBytes returns an unsafe bytes slice reference of s.
// The caller must treat returned slice as immutable.
//
// WARNING: Use carefully. The returned result must not leak to the end user.
export function unsafe_bytes(s: string) -> [byte] {
    let mutable b: [byte] = nil
    _ = b
    let src = (((&s) as unsafe::Pointer) as (&StringHeader))
    let mutable dst = (((&b) as unsafe::Pointer) as (&SliceHeader))
    dst.data = src.data
    dst.len = src.len
    dst.cap = src.len
    return b
}

// Builder builds a set of strings with shared lifetime.
// This differs from strings.Builder, which is for building a single string.
export struct Builder {
    buf: [byte],
}

// AppendFullName is equivalent to protoreflect.FullName.Append,
// but optimized for large batches where each name has a shared lifetime.
export function (mutable sb: &Builder).append_full_name(prefix: protoreflect::FullName, name: protoreflect::Name) -> protoreflect::FullName {
    let mutable n = prefix.length() + ".".length() + name.length()
    if prefix.length() == 0 {
        n -= ".".length()
    }
    sb.grow(n)
    sb.buf = sb.buf.extend(prefix)
    sb.buf = sb.buf.appending('.')
    sb.buf = sb.buf.extend(name)
    return (sb.last(n) as protoreflect::FullName)
}

// MakeString is equivalent to string(b), but optimized for large batches
// with a shared lifetime.
export function (mutable sb: &Builder).make_string(b: [byte]) -> string {
    sb.grow(b.length())
    sb.buf = sb.buf.extend(b)
    return sb.last(b.length())
}

function (mutable sb: &Builder).grow(n: integer) {
    if (sb.buf.capacity() - sb.buf.length()) >= n {
        return
    }
    sb.buf = ([byte])::with_capacity(2 * (sb.buf.capacity() + n))
}

function (sb: &Builder).last(n: integer) -> string {
    return unsafe_string(sb.buf[sb.buf.length() - n..])
}

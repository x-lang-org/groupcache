// Copyright 2019 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

//x:build purego || appengine

module impl

import reflect
import "google.golang.org/protobuf/encoding/protowire"

function size_enum(p: Pointer_1, f: &CoderFieldInfo, _: MarshalOptions) -> integer {
    let v = p.v.elem().int()
    return f.tagsize + protowire::size_varint((v as uint64))
}

function append_enum(mutable b: [byte], p: Pointer_1, f: &CoderFieldInfo, opts: MarshalOptions) -> ([byte], Error) {
    let v = p.v.elem().int()
    b = protowire::append_varint(b, f.wiretag)
    b = protowire::append_varint(b, (v as uint64))
    return (b, nil)
}

function consume_enum(b: [byte], p: Pointer_1, wtyp: protowire::Type, f: &CoderFieldInfo, _: UnmarshalOptions) -> (UnmarshalOutput, Error) {
    let mutable out: UnmarshalOutput = UnmarshalOutput {}
    _ = out
    if wtyp != protowire::VARINT_TYPE {
        return (out, err_unknown)
    }
    let (v, n) = protowire::consume_varint(b)
    if n < 0 {
        return (out, err_decode)
    }
    p.v.elem().set_int((v as int64))
    out.n = n
    return (out, nil)
}

function merge_enum(dst: Pointer_1, src: Pointer_1, _: &CoderFieldInfo, _: MergeOptions) {
    dst.v.elem().set(src.v.elem())
}

let coder_enum = PointerCoderFuncs { size: size_enum, marshal: append_enum, unmarshal: consume_enum, merge: merge_enum }

function size_enum_no_zero(p: Pointer_1, f: &CoderFieldInfo, opts: MarshalOptions) -> integer {
    if p.v.elem().int() == 0 {
        return 0
    }
    return size_enum(p, f, opts)
}

function append_enum_no_zero(b: [byte], p: Pointer_1, f: &CoderFieldInfo, opts: MarshalOptions) -> ([byte], Error) {
    if p.v.elem().int() == 0 {
        return (b, nil)
    }
    return append_enum(b, p, f, opts)
}

function merge_enum_no_zero(dst: Pointer_1, src: Pointer_1, _: &CoderFieldInfo, _: MergeOptions) {
    if src.v.elem().int() != 0 {
        dst.v.elem().set(src.v.elem())
    }
}

let coder_enum_no_zero = PointerCoderFuncs { size: size_enum_no_zero, marshal: append_enum_no_zero, unmarshal: consume_enum, merge: merge_enum_no_zero }

function size_enum_ptr(p: Pointer_1, f: &CoderFieldInfo, opts: MarshalOptions) -> integer {
    return size_enum(Pointer_1 { p: p.v.elem() }, f, opts)
}

function append_enum_ptr(b: [byte], p: Pointer_1, f: &CoderFieldInfo, opts: MarshalOptions) -> ([byte], Error) {
    return append_enum(b, Pointer_1 { p: p.v.elem() }, f, opts)
}

function consume_enum_ptr(b: [byte], p: Pointer_1, wtyp: protowire::Type, f: &CoderFieldInfo, opts: UnmarshalOptions) -> (UnmarshalOutput, Error) {
    let mutable out: UnmarshalOutput = UnmarshalOutput {}
    _ = out
    if wtyp != protowire::VARINT_TYPE {
        return (out, err_unknown)
    }
    if p.v.elem().is_nil() {
        p.v.elem().set(reflect::new(p.v.elem().type().elem()))
    }
    return consume_enum(b, Pointer_1 { p: p.v.elem() }, wtyp, f, opts)
}

function merge_enum_ptr(dst: Pointer_1, src: Pointer_1, _: &CoderFieldInfo, _: MergeOptions) {
    if not src.v.elem().is_nil() {
        let v = reflect::new(dst.v.type().elem().elem())
        v.elem().set(src.v.elem().elem())
        dst.v.elem().set(v)
    }
}

let coder_enum_ptr = PointerCoderFuncs { size: size_enum_ptr, marshal: append_enum_ptr, unmarshal: consume_enum_ptr, merge: merge_enum_ptr }

function size_enum_slice(p: Pointer_1, f: &CoderFieldInfo, opts: MarshalOptions) -> integer {
    let mutable size: integer = 0
    _ = size
    let s = p.v.elem()
    {
        let (mutable i, llen) = (0, s.len())
        while i < llen {
            size += protowire::size_varint((s.index(i).int() as uint64)) + f.tagsize
            i += 1
        }
    }
    return size
}

function append_enum_slice(mutable b: [byte], p: Pointer_1, f: &CoderFieldInfo, opts: MarshalOptions) -> ([byte], Error) {
    let s = p.v.elem()
    {
        let (mutable i, llen) = (0, s.len())
        while i < llen {
            b = protowire::append_varint(b, f.wiretag)
            b = protowire::append_varint(b, (s.index(i).int() as uint64))
            i += 1
        }
    }
    return (b, nil)
}

function consume_enum_slice(mutable b: [byte], p: Pointer_1, wtyp: protowire::Type, f: &CoderFieldInfo, opts: UnmarshalOptions) -> (UnmarshalOutput, Error) {
    let mutable out: UnmarshalOutput = UnmarshalOutput {}
    _ = out
    let s = p.v.elem()
    if wtyp == protowire::BYTES_TYPE {
        let (mutable b_1, n) = protowire::consume_bytes(b)
        if n < 0 {
            return (out, err_decode)
        }
        while b_1.length() > 0 {
            let (v, n_1) = protowire::consume_varint(b_1)
            if n_1 < 0 {
                return (out, err_decode)
            }
            let rv = reflect::new(s.type().elem()).elem()
            rv.set_int((v as int64))
            s.set(reflect::append(s, rv))
            b_1 = b_1[n_1..]
        }
        out.n = n
        return (out, nil)
    }
    if wtyp != protowire::VARINT_TYPE {
        return (out, err_unknown)
    }
    let (v_1, n_2) = protowire::consume_varint(b)
    if n_2 < 0 {
        return (out, err_decode)
    }
    let rv_1 = reflect::new(s.type().elem()).elem()
    rv_1.set_int((v_1 as int64))
    s.set(reflect::append(s, rv_1))
    out.n = n_2
    return (out, nil)
}

function merge_enum_slice(dst: Pointer_1, src: Pointer_1, _: &CoderFieldInfo, _: MergeOptions) {
    dst.v.elem().set(reflect::append_slice(dst.v.elem(), src.v.elem()))
}

let coder_enum_slice = PointerCoderFuncs { size: size_enum_slice, marshal: append_enum_slice, unmarshal: consume_enum_slice, merge: merge_enum_slice }

function size_enum_packed_slice(p: Pointer_1, f: &CoderFieldInfo, opts: MarshalOptions) -> integer {
    let s = p.v.elem()
    let llen = s.len()
    if llen == 0 {
        return 0
    }
    let mutable n = 0
    {
        let mutable i = 0
        while i < llen {
            n += protowire::size_varint((s.index(i).int() as uint64))
            i += 1
        }
    }
    return f.tagsize + protowire::size_bytes(n)
}

function append_enum_packed_slice(mutable b: [byte], p: Pointer_1, f: &CoderFieldInfo, opts: MarshalOptions) -> ([byte], Error) {
    let s = p.v.elem()
    let llen = s.len()
    if llen == 0 {
        return (b, nil)
    }
    b = protowire::append_varint(b, f.wiretag)
    let mutable n = 0
    {
        let mutable i = 0
        while i < llen {
            n += protowire::size_varint((s.index(i).int() as uint64))
            i += 1
        }
    }
    b = protowire::append_varint(b, (n as uint64))
    {
        let mutable i_1 = 0
        while i_1 < llen {
            b = protowire::append_varint(b, (s.index(i_1).int() as uint64))
            i_1 += 1
        }
    }
    return (b, nil)
}

let coder_enum_packed_slice = PointerCoderFuncs { size: size_enum_packed_slice, marshal: append_enum_packed_slice, unmarshal: consume_enum_slice, merge: merge_enum_slice }

// Copyright 2018 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

//x:build purego || appengine

module impl

import fmt
import reflect
import sync

export const UNSAFE_ENABLED = false

// Pointer is an opaque pointer type.
export interface Pointer {}

// offset represents the offset to a struct field, accessible from a pointer.
// The offset is the field index into a struct.
struct Offset {
    index: integer,
    export: Exporter,
}

// offsetOf returns a field offset for the struct field.
function offset_of(f: reflect::StructField, x: Exporter) -> Offset {
    if f.index.length() != 1 {
        panic("embedded structs are not supported")
    }
    if f.pkg_path == "" {
        return Offset { index: f.index[0] }
    }
    if x == nil {
        panic("exporter must be provided for unexported field")
    }
    return Offset { index: f.index[0], export: x }
}

// IsValid reports whether the offset is valid.
export function (f: Offset).is_valid() -> boolean {
    return f.index >= 0
}

// invalidOffset is an invalid field offset.
let invalid_offset = Offset { index: -1 }

// zeroOffset is a noop when calling pointer.Apply.
let zero_offset = Offset { index: 0 }

// pointer is an abstract representation of a pointer to a struct or field.
struct Pointer_1 {
    v: reflect::Value,
}

// pointerOf returns p as a pointer.
function pointer_of(p: Pointer) -> Pointer_1 {
    return pointer_of_iface(p)
}

// pointerOfValue returns v as a pointer.
function pointer_of_value(v: reflect::Value) -> Pointer_1 {
    return Pointer_1 { v: v }
}

// pointerOfIface returns the pointer portion of an interface.
function pointer_of_iface(v: any) -> Pointer_1 {
    return Pointer_1 { v: reflect::value_of(v) }
}

// IsNil reports whether the pointer is nil.
export function (p: Pointer_1).is_nil() -> boolean {
    return p.v.is_nil()
}

// Apply adds an offset to the pointer to derive a new pointer
// to a specified field. The current pointer must be pointing at a struct.
export function (p: Pointer_1).apply(f: Offset) -> Pointer_1 {
    if f.export != nil {
        {
            let v = reflect::value_of(f.export(p.v.interface(), f.index))
            if v.is_valid() {
                return Pointer_1 { v: v }
            }
        }
    }
    return Pointer_1 { v: p.v.elem().field(f.index).addr() }
}

// AsValueOf treats p as a pointer to an object of type t and returns the value.
// It is equivalent to reflect.ValueOf(p.AsIfaceOf(t))
export function (p: Pointer_1).as_value_of(t: reflect::Type) -> reflect::Value {
    {
        let got = p.v.type().elem()
        if got != t {
            panic(fmt::sprintf("invalid type: got %v, want %v", got, t))
        }
    }
    return p.v
}

// AsIfaceOf treats p as a pointer to an object of type t and returns the value.
// It is equivalent to p.AsValueOf(t).Interface()
export function (p: Pointer_1).as_iface_of(t: reflect::Type) -> any {
    return p.as_value_of(t).interface()
}

export function (p: Pointer_1).bool() -> &boolean {
    return assert_as<&boolean>(p.v.interface())
}

export function (p: Pointer_1).bool_ptr() -> &&boolean {
    return assert_as<&&boolean>(p.v.interface())
}

export function (p: Pointer_1).bool_slice() -> &[boolean] {
    return assert_as<&[boolean]>(p.v.interface())
}

export function (p: Pointer_1).int32() -> &int32 {
    return assert_as<&int32>(p.v.interface())
}

export function (p: Pointer_1).int32_ptr() -> &&int32 {
    return assert_as<&&int32>(p.v.interface())
}

export function (p: Pointer_1).int32_slice() -> &[int32] {
    return assert_as<&[int32]>(p.v.interface())
}

export function (p: Pointer_1).int64() -> &int64 {
    return assert_as<&int64>(p.v.interface())
}

export function (p: Pointer_1).int64_ptr() -> &&int64 {
    return assert_as<&&int64>(p.v.interface())
}

export function (p: Pointer_1).int64_slice() -> &[int64] {
    return assert_as<&[int64]>(p.v.interface())
}

export function (p: Pointer_1).uint32() -> &uint32 {
    return assert_as<&uint32>(p.v.interface())
}

export function (p: Pointer_1).uint32_ptr() -> &&uint32 {
    return assert_as<&&uint32>(p.v.interface())
}

export function (p: Pointer_1).uint32_slice() -> &[uint32] {
    return assert_as<&[uint32]>(p.v.interface())
}

export function (p: Pointer_1).uint64() -> &uint64 {
    return assert_as<&uint64>(p.v.interface())
}

export function (p: Pointer_1).uint64_ptr() -> &&uint64 {
    return assert_as<&&uint64>(p.v.interface())
}

export function (p: Pointer_1).uint64_slice() -> &[uint64] {
    return assert_as<&[uint64]>(p.v.interface())
}

export function (p: Pointer_1).float32() -> &float32 {
    return assert_as<&float32>(p.v.interface())
}

export function (p: Pointer_1).float32_ptr() -> &&float32 {
    return assert_as<&&float32>(p.v.interface())
}

export function (p: Pointer_1).float32_slice() -> &[float32] {
    return assert_as<&[float32]>(p.v.interface())
}

export function (p: Pointer_1).float64() -> &float {
    return assert_as<&float>(p.v.interface())
}

export function (p: Pointer_1).float64_ptr() -> &&float {
    return assert_as<&&float>(p.v.interface())
}

export function (p: Pointer_1).float64_slice() -> &[float] {
    return assert_as<&[float]>(p.v.interface())
}

export function (p: Pointer_1).string() -> &string {
    return assert_as<&string>(p.v.interface())
}

export function (p: Pointer_1).string_ptr() -> &&string {
    return assert_as<&&string>(p.v.interface())
}

export function (p: Pointer_1).string_slice() -> &[string] {
    return assert_as<&[string]>(p.v.interface())
}

export function (p: Pointer_1).bytes() -> &[byte] {
    return assert_as<&[byte]>(p.v.interface())
}

export function (p: Pointer_1).bytes_ptr() -> &&[byte] {
    return assert_as<&&[byte]>(p.v.interface())
}

export function (p: Pointer_1).bytes_slice() -> &[[byte]] {
    return assert_as<&[[byte]]>(p.v.interface())
}

export function (p: Pointer_1).weak_fields() -> &WeakFields_1 {
    return (assert_as<&WeakFields>(p.v.interface()) as (&WeakFields_1))
}

export function (p: Pointer_1).extensions() -> &{int32: ExtensionField} {
    return assert_as<&{int32: ExtensionField}>(p.v.interface())
}

export function (p: Pointer_1).elem() -> Pointer_1 {
    return Pointer_1 { v: p.v.elem() }
}

// PointerSlice copies []*T from p as a new []pointer.
// This behavior differs from the implementation in pointer_unsafe.go.
export function (p: Pointer_1).pointer_slice() -> [Pointer_1] {
    if p.v.is_nil() {
        return nil
    }
    let n = p.v.elem().len()
    let mutable s = ([Pointer_1])::with_length(n)
    {
        let mutable i = 0
        while i < n {
            s[i] = Pointer_1 { v: p.v.elem().index(i) }
            i += 1
        }
    }
    return s
}

// AppendPointerSlice appends v to p, which must be a []*T.
export function (p: Pointer_1).append_pointer_slice(v: Pointer_1) {
    let sp = p.v.elem()
    sp.set(reflect::append(sp, v.v))
}

// SetPointer sets *p to v.
export function (p: Pointer_1).set_pointer(v: Pointer_1) {
    p.v.elem().set(v.v)
}

function grow_slice(p: Pointer_1, add_cap: integer) {
    let in = p.v.elem()
    let out = reflect::make_slice(in.type(), in.len(), in.len() + add_cap)
    reflect::copy(out, in)
    p.v.elem().set(out)
}

function (p: Pointer_1).grow_bool_slice(add_cap: integer) {
    grow_slice(p, add_cap)
}

function (p: Pointer_1).grow_int32_slice(add_cap: integer) {
    grow_slice(p, add_cap)
}

function (p: Pointer_1).grow_uint32_slice(add_cap: integer) {
    grow_slice(p, add_cap)
}

function (p: Pointer_1).grow_int64_slice(add_cap: integer) {
    grow_slice(p, add_cap)
}

function (p: Pointer_1).grow_uint64_slice(add_cap: integer) {
    grow_slice(p, add_cap)
}

function (p: Pointer_1).grow_float64_slice(add_cap: integer) {
    grow_slice(p, add_cap)
}

function (p: Pointer_1).grow_float32_slice(add_cap: integer) {
    grow_slice(p, add_cap)
}

export function (self_recv: Export).message_state_of(p: Pointer) -> &MessageState_1 {
    panic("not supported")
}

function (ms: &MessageState_1).pointer() -> Pointer_1 {
    panic("not supported")
}

function (ms: &MessageState_1).message_info() -> &MessageInfo {
    panic("not supported")
}

export function (ms: &MessageState_1).load_message_info() -> &MessageInfo {
    panic("not supported")
}

export function (ms: &MessageState_1).store_message_info(mi: &MessageInfo) {
    panic("not supported")
}

struct AtomicNilMessage {
    once: sync::Once,
    m: MessageReflectWrapper,
}

export function (mutable m: &AtomicNilMessage).init(mi: &MessageInfo) -> &MessageReflectWrapper {
    m.once.do(function() {
        m.m.p = pointer_of_iface(reflect::zero(mi.go_reflect_type).interface())
        m.m.mi = mi
    })
    return &m.m
}

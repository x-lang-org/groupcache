// Copyright 2019 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

module impl

import fmt
import "google.golang.org/protobuf/reflect/protoreflect"
import "google.golang.org/protobuf/reflect/protoregistry"

// weakFields adds methods to the exported WeakFields type for internal use.
//
// The exported type is an alias to an unnamed type, so methods can't be
// defined directly on it.
type WeakFields_1 = WeakFields

function (w: WeakFields_1).get_1(num: protoreflect::FieldNumber) -> (protoreflect::ProtoMessage, boolean) {
    let (m, ok) = w[(num as int32)]
    return (m, ok)
}

function (w: &WeakFields_1).set_1(num: protoreflect::FieldNumber, m: protoreflect::ProtoMessage) {
    if *w == nil {
        *w = make(WeakFields_1)
    }
    (*w)[(num as int32)] = m
}

function (w: &WeakFields_1).clear_1(num: protoreflect::FieldNumber) {
    (*w).remove((num as int32))
}

export function (self_recv: Export).has_weak(w: WeakFields, num: protoreflect::FieldNumber) -> boolean {
    let (_, ok) = w[(num as int32)]
    return ok
}

export function (self_recv: Export).clear_weak(w: &WeakFields, num: protoreflect::FieldNumber) {
    (*w).remove((num as int32))
}

export function (self_recv: Export).get_weak(w: WeakFields, num: protoreflect::FieldNumber, name: protoreflect::FullName) -> protoreflect::ProtoMessage {
    {
        let (m, ok) = w[(num as int32)]
        if ok {
            return m
        }
    }
    let (mt, _) = protoregistry::global_types.find_message_by_name(name)
    if mt == nil {
        panic(fmt::sprintf("message %v for weak field is not linked in", name))
    }
    return mt.zero().interface()
}

export function (self_recv: Export).set_weak(w: &WeakFields, num: protoreflect::FieldNumber, name: protoreflect::FullName, m: protoreflect::ProtoMessage) {
    if m != nil {
        let (mt, _) = protoregistry::global_types.find_message_by_name(name)
        if mt == nil {
            panic(fmt::sprintf("message %v for weak field is not linked in", name))
        }
        if mt != m.proto_reflect().type() {
            panic(fmt::sprintf("invalid message type for weak field: got %T, want %T", m, mt.zero().interface()))
        }
    }
    if (m == nil) or not m.proto_reflect().is_valid() {
        (*w).remove((num as int32))
        return
    }
    if *w == nil {
        *w = make(WeakFields_1)
    }
    (*w)[(num as int32)] = m
}

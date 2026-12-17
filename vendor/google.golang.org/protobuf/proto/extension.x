// Copyright 2019 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

module proto

import "google.golang.org/protobuf/reflect/protoreflect"

// HasExtension reports whether an extension field is populated.
// It returns false if m is invalid or if xt does not extend m.
export function has_extension(m: Message, xt: protoreflect::ExtensionType) -> boolean {
    if m == nil {
        return false
    }
    if (xt == nil) or (m.proto_reflect().descriptor() != xt.type_descriptor().containing_message()) {
        return false
    }
    return m.proto_reflect().has(xt.type_descriptor())
}

// ClearExtension clears an extension field such that subsequent
// [HasExtension] calls return false.
// It panics if m is invalid or if xt does not extend m.
export function clear_extension(m: Message, xt: protoreflect::ExtensionType) {
    m.proto_reflect().clear(xt.type_descriptor())
}

// GetExtension retrieves the value for an extension field.
// If the field is unpopulated, it returns the default value for
// scalars and an immutable, empty value for lists or messages.
// It panics if xt does not extend m.
export function get_extension(m: Message, xt: protoreflect::ExtensionType) -> any {
    if m == nil {
        return xt.interface_of(xt.zero())
    }
    return xt.interface_of(m.proto_reflect().get(xt.type_descriptor()))
}

// SetExtension stores the value of an extension field.
// It panics if m is invalid, xt does not extend m, or if type of v
// is invalid for the specified extension field.
export function set_extension(m: Message, xt: protoreflect::ExtensionType, v: any) {
    let xd = xt.type_descriptor()
    let pv = xt.value_of(v)
    let mutable is_valid = true
    when {
        xd.is_list() => {
            is_valid = pv.list().is_valid()
        }
        xd.is_map() => {
            is_valid = pv.map().is_valid()
        }
        (xd.message() != nil) => {
            is_valid = pv.message().is_valid()
        }
    }
    if not is_valid {
        m.proto_reflect().clear(xd)
        return
    }
    m.proto_reflect().set(xd, pv)
}

// RangeExtensions iterates over every populated extension field in m in an
// undefined order, calling f for each extension type and value encountered.
// It returns immediately if f returns false.
// While iterating, mutating operations may only be performed
// on the current extension field.
export function range_extensions(m: Message, f: (protoreflect::ExtensionType, any) -> boolean) {
    if m == nil {
        return
    }
    m.proto_reflect().range(function(fd: protoreflect::FieldDescriptor, v: protoreflect::Value) -> boolean {
        if fd.is_extension() {
            let xt = assert_as<protoreflect::ExtensionTypeDescriptor>(fd).type()
            let vi = xt.interface_of(v)
            return f(xt, vi)
        }
        return true
    })
}

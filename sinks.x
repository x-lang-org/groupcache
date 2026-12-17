/*
Copyright 2012 Google Inc.

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

     http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
*/

module groupcache

import errors
import "github.com/golang/protobuf/proto"

// A Sink receives data from a Get call.
//
// Implementation of Getter must call exactly one of the Set methods
// on success.
export interface Sink {
    function set_string(s: string) -> Error
    function set_bytes(v: [byte]) -> Error
    function set_proto(m: proto::Message) -> Error
    private function view() -> (ByteView, Error)
}

function clone_bytes(b: [byte]) -> [byte] {
    let c = ([byte])::with_length(b.length())
    c.copy_from(b)
    return c
}

function set_sink_view(s: Sink, v: ByteView) -> Error {
    interface ViewSetter {
        private function set_view(v: ByteView) -> Error
    }
    {
        let (vs, ok) = try_as<ViewSetter>(s)
        if ok {
            return vs.set_view(v)
        }
    }
    if v.b != nil {
        return s.set_bytes(v.b)
    }
    return s.set_string(v.s)
}

// StringSink returns a Sink that populates the provided string pointer.
export function string_sink(sp: &string) -> Sink {
    return &StringSink { sp: sp }
}

struct StringSink {
    sp: &string,
    v: ByteView,
}

function (s: &StringSink).view() -> (ByteView, Error) {
    return (s.v, nil)
}

export function (mutable s: &StringSink).set_string(v: string) -> Error {
    s.v.b = nil
    s.v.s = v
    *s.sp = v
    return nil
}

export function (s: &StringSink).set_bytes(v: [byte]) -> Error {
    return s.set_string((v as string))
}

export function (mutable s: &StringSink).set_proto(m: proto::Message) -> Error {
    let (b, err) = proto::marshal(m)
    if err != nil {
        return err
    }
    s.v.b = b
    *s.sp = (b as string)
    return nil
}

// ByteViewSink returns a Sink that populates a ByteView.
export function byte_view_sink(dst: &ByteView) -> Sink {
    if dst == nil {
        panic("nil dst")
    }
    return &ByteViewSink { dst: dst }
}

struct ByteViewSink {
    dst: &ByteView,
}

function (s: &ByteViewSink).set_view(v: ByteView) -> Error {
    *s.dst = v
    return nil
}

function (s: &ByteViewSink).view() -> (ByteView, Error) {
    return (*s.dst, nil)
}

export function (s: &ByteViewSink).set_proto(m: proto::Message) -> Error {
    let (b, err) = proto::marshal(m)
    if err != nil {
        return err
    }
    *s.dst = ByteView { b: b }
    return nil
}

export function (s: &ByteViewSink).set_bytes(b: [byte]) -> Error {
    *s.dst = ByteView { b: clone_bytes(b) }
    return nil
}

export function (s: &ByteViewSink).set_string(v: string) -> Error {
    *s.dst = ByteView { s: v }
    return nil
}

// ProtoSink returns a sink that unmarshals binary proto values into m.
export function proto_sink(m: proto::Message) -> Sink {
    return &ProtoSink { dst: m }
}

struct ProtoSink {
    dst: proto::Message,
    typ: string,
    v: ByteView,
}

function (s: &ProtoSink).view() -> (ByteView, Error) {
    return (s.v, nil)
}

export function (mutable s: &ProtoSink).set_bytes(b: [byte]) -> Error {
    let err = proto::unmarshal(b, s.dst)
    if err != nil {
        return err
    }
    s.v.b = clone_bytes(b)
    s.v.s = ""
    return nil
}

export function (mutable s: &ProtoSink).set_string(v: string) -> Error {
    let b = (v as [byte])
    let err = proto::unmarshal(b, s.dst)
    if err != nil {
        return err
    }
    s.v.b = b
    s.v.s = ""
    return nil
}

export function (mutable s: &ProtoSink).set_proto(m: proto::Message) -> Error {
    let (b, mutable err) = proto::marshal(m)
    if err != nil {
        return err
    }
    err = proto::unmarshal(b, s.dst)
    if err != nil {
        return err
    }
    s.v.b = b
    s.v.s = ""
    return nil
}

// AllocatingByteSliceSink returns a Sink that allocates
// a byte slice to hold the received value and assigns
// it to *dst. The memory is not retained by groupcache.
export function allocating_byte_slice_sink(dst: &[byte]) -> Sink {
    return &AllocBytesSink { dst: dst }
}

struct AllocBytesSink {
    dst: &[byte],
    v: ByteView,
}

function (s: &AllocBytesSink).view() -> (ByteView, Error) {
    return (s.v, nil)
}

function (mutable s: &AllocBytesSink).set_view(v: ByteView) -> Error {
    if v.b != nil {
        *s.dst = clone_bytes(v.b)
    } else {
        *s.dst = (v.s as [byte])
    }
    s.v = v
    return nil
}

export function (s: &AllocBytesSink).set_proto(m: proto::Message) -> Error {
    let (b, err) = proto::marshal(m)
    if err != nil {
        return err
    }
    return s.set_bytes_owned(b)
}

export function (s: &AllocBytesSink).set_bytes(b: [byte]) -> Error {
    return s.set_bytes_owned(clone_bytes(b))
}

function (mutable s: &AllocBytesSink).set_bytes_owned(b: [byte]) -> Error {
    if s.dst == nil {
        return errors::new("nil AllocatingByteSliceSink *[]byte dst")
    }
    *s.dst = clone_bytes(b)
    s.v.b = b
    s.v.s = ""
    return nil
}

export function (mutable s: &AllocBytesSink).set_string(v: string) -> Error {
    if s.dst == nil {
        return errors::new("nil AllocatingByteSliceSink *[]byte dst")
    }
    *s.dst = (v as [byte])
    s.v.b = nil
    s.v.s = v
    return nil
}

// TruncatingByteSliceSink returns a Sink that writes up to len(*dst)
// bytes to *dst. If more bytes are available, they're silently
// truncated. If fewer bytes are available than len(*dst), *dst
// is shrunk to fit the number of bytes available.
export function truncating_byte_slice_sink(dst: &[byte]) -> Sink {
    return &TruncBytesSink { dst: dst }
}

struct TruncBytesSink {
    dst: &[byte],
    v: ByteView,
}

function (s: &TruncBytesSink).view() -> (ByteView, Error) {
    return (s.v, nil)
}

export function (s: &TruncBytesSink).set_proto(m: proto::Message) -> Error {
    let (b, err) = proto::marshal(m)
    if err != nil {
        return err
    }
    return s.set_bytes_owned(b)
}

export function (s: &TruncBytesSink).set_bytes(b: [byte]) -> Error {
    return s.set_bytes_owned(clone_bytes(b))
}

function (mutable s: &TruncBytesSink).set_bytes_owned(b: [byte]) -> Error {
    if s.dst == nil {
        return errors::new("nil TruncatingByteSliceSink *[]byte dst")
    }
    let n = (*s.dst).copy_from(b)
    if n < (*s.dst).length() {
        *s.dst = (*s.dst)[..<n]
    }
    s.v.b = b
    s.v.s = ""
    return nil
}

export function (mutable s: &TruncBytesSink).set_string(v: string) -> Error {
    if s.dst == nil {
        return errors::new("nil TruncatingByteSliceSink *[]byte dst")
    }
    let n = (*s.dst).copy_from(v)
    if n < (*s.dst).length() {
        *s.dst = (*s.dst)[..<n]
    }
    s.v.b = nil
    s.v.s = v
    return nil
}

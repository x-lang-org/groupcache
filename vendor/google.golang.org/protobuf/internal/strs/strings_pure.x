// Copyright 2018 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

//x:build purego || appengine

module strs

import "google.golang.org/protobuf/reflect/protoreflect" as pref

export function unsafe_string(b: [byte]) -> string {
    return (b as string)
}

export function unsafe_bytes(s: string) -> [byte] {
    return (s as [byte])
}

export struct Builder {
}

export function (self_recv: &Builder).append_full_name(prefix: pref::FullName, name: pref::Name) -> pref::FullName {
    return prefix.append(name)
}

export function (self_recv: &Builder).make_string(b: [byte]) -> string {
    return (b as string)
}

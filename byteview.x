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

import bytes
import errors
import io
import strings

// A ByteView holds an immutable view of bytes.
// Internally it wraps either a []byte or a string,
// but that detail is invisible to callers.
//
// A ByteView is meant to be used as a value type, not
// a pointer (like a time.Time).
export struct ByteView {
    b: [byte],
    s: string,
}

// Len returns the view's length.
export function (v: ByteView).len() -> integer {
    if v.b != nil {
        return v.b.length()
    }
    return v.s.length()
}

// ByteSlice returns a copy of the data as a byte slice.
export function (v: ByteView).byte_slice() -> [byte] {
    if v.b != nil {
        return clone_bytes(v.b)
    }
    return (v.s as [byte])
}

// String returns the data as a string, making a copy if necessary.
export function (v: ByteView).string() -> string {
    if v.b != nil {
        return (v.b as string)
    }
    return v.s
}

// At returns the byte at index i.
export function (v: ByteView).at(i: integer) -> byte {
    if v.b != nil {
        return v.b[i]
    }
    return v.s[i]
}

// Slice slices the view between the provided from and to indices.
export function (v: ByteView).slice(from: integer, to: integer) -> ByteView {
    if v.b != nil {
        return ByteView { b: v.b[from..<to] }
    }
    return ByteView { s: v.s[from..<to] }
}

// SliceFrom slices the view from the provided index until the end.
export function (v: ByteView).slice_from(from: integer) -> ByteView {
    if v.b != nil {
        return ByteView { b: v.b[from..] }
    }
    return ByteView { s: v.s[from..] }
}

// Copy copies b into dest and returns the number of bytes copied.
export function (v: ByteView).copy(dest: [byte]) -> integer {
    if v.b != nil {
        return dest.copy_from(v.b)
    }
    return dest.copy_from(v.s)
}

// Equal returns whether the bytes in b are the same as the bytes in
// b2.
export function (v: ByteView).equal(b2: ByteView) -> boolean {
    if b2.b == nil {
        return v.equal_string(b2.s)
    }
    return v.equal_bytes(b2.b)
}

// EqualString returns whether the bytes in b are the same as the bytes
// in s.
export function (v: ByteView).equal_string(s: string) -> boolean {
    if v.b == nil {
        return v.s == s
    }
    let l = v.len()
    if s.length() != l {
        return false
    }
    for (i, bi) in v.b {
        if bi != s[i] {
            return false
        }
    }
    return true
}

// EqualBytes returns whether the bytes in b are the same as the bytes
// in b2.
export function (v: ByteView).equal_bytes(b2: [byte]) -> boolean {
    if v.b != nil {
        return bytes::equal(v.b, b2)
    }
    let l = v.len()
    if b2.length() != l {
        return false
    }
    for (i, bi) in b2 {
        if bi != v.s[i] {
            return false
        }
    }
    return true
}

// Reader returns an io.ReadSeeker for the bytes in v.
export function (v: ByteView).reader() -> io::ReadSeeker {
    if v.b != nil {
        return bytes::new_reader(v.b)
    }
    return strings::new_reader(v.s)
}

// ReadAt implements io.ReaderAt on the bytes in v.
export function (v: ByteView).read_at(p: [byte], off: int64) -> (integer, Error) {
    let mutable n: integer = 0
    _ = n
    let mutable err: Error = nil
    _ = err
    if off < 0 {
        return (0, errors::new("view: invalid offset"))
    }
    if off >= (v.len() as int64) {
        return (0, io::eof)
    }
    n = v.slice_from((off as integer)).copy(p)
    if n < p.length() {
        err = io::eof
    }
    return (n, err)
}

// WriteTo implements io.WriterTo on the bytes in v.
export function (v: ByteView).write_to(w: io::Writer) -> (int64, Error) {
    let mutable n: int64 = 0
    _ = n
    let mutable err: Error = nil
    _ = err
    let mutable m: integer = 0
    if v.b != nil {
        (m, err) = w.write(v.b)
    } else {
        (m, err) = io::write_string(w, v.s)
    }
    if (err == nil) and (m < v.len()) {
        err = io::err_short_write
    }
    n = (m as int64)
    return (n, err)
}

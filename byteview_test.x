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
import fmt
import io
import io.ioutil
import testing

export function test_byte_view(t: &testing::T) {
    for s in ([string]) { "", "x", "yy" } {
        for v in ([ByteView]) { of((s as [byte])), of(s) } {
            let name = fmt::sprintf("string %q, view %+v", s, v)
            if v.len() != s.length() {
                t.errorf("%s: Len = %d; want %d", name, v.len(), s.length())
            }
            if v.string() != s {
                t.errorf("%s: String = %q; want %q", name, v.string(), s)
            }
            let long_dest: [byte; 3] = ([byte; 3])::zero()
            {
                let n = v.copy(long_dest[..])
                if n != s.length() {
                    t.errorf("%s: long Copy = %d; want %d", name, n, s.length())
                }
            }
            let short_dest: [byte; 1] = ([byte; 1])::zero()
            {
                let n_1 = v.copy(short_dest[..])
                if n_1 != min(s.length(), 1) {
                    t.errorf("%s: short Copy = %d; want %d", name, n_1, min(s.length(), 1))
                }
            }
            {
                let (got, err) = ioutil::read_all(v.reader())
                if (err != nil) or ((got as string) != s) {
                    t.errorf("%s: Reader = %q, %v; want %q", name, got, err, s)
                }
            }
            {
                let (got_1, err_1) = ioutil::read_all(io::new_section_reader(v, 0, (s.length() as int64)))
                if (err_1 != nil) or ((got_1 as string) != s) {
                    t.errorf("%s: SectionReader of ReaderAt = %q, %v; want %q", name, got_1, err_1, s)
                }
            }
            let dest: bytes::Buffer = bytes::Buffer {}
            {
                let (_, err_2) = v.write_to(&dest)
                if (err_2 != nil) or not bytes::equal(dest.bytes(), (s as [byte])) {
                    t.errorf("%s: WriteTo = %q, %v; want %q", name, dest.bytes(), err_2, s)
                }
            }
        }
    }
}

// of returns a byte view of the []byte or string in x.
function of(x: any) -> ByteView {
    {
        let (bytes_1, ok) = try_as<[byte]>(x)
        if ok {
            return ByteView { b: bytes_1 }
        }
    }
    return ByteView { s: assert_as<string>(x) }
}

export function test_byte_view_equal(t: &testing::T) {
    let tests = ([struct { a: any, b: any, want: boolean }]) { struct { a: any, b: any, want: boolean } { a: "x", b: "x", want: true }, struct { a: any, b: any, want: boolean } { a: "x", b: "y", want: false }, struct { a: any, b: any, want: boolean } { a: "x", b: "yy", want: false }, struct { a: any, b: any, want: boolean } { a: ("x" as [byte]), b: ("x" as [byte]), want: true }, struct { a: any, b: any, want: boolean } { a: ("x" as [byte]), b: ("y" as [byte]), want: false }, struct { a: any, b: any, want: boolean } { a: ("x" as [byte]), b: ("yy" as [byte]), want: false }, struct { a: any, b: any, want: boolean } { a: ("x" as [byte]), b: "x", want: true }, struct { a: any, b: any, want: boolean } { a: ("x" as [byte]), b: "y", want: false }, struct { a: any, b: any, want: boolean } { a: ("x" as [byte]), b: "yy", want: false }, struct { a: any, b: any, want: boolean } { a: "x", b: ("x" as [byte]), want: true }, struct { a: any, b: any, want: boolean } { a: "x", b: ("y" as [byte]), want: false }, struct { a: any, b: any, want: boolean } { a: "x", b: ("yy" as [byte]), want: false } }
    for (i, tt) in tests {
        let va = of(tt.a)
        {
            let (bytes_1, ok) = try_as<[byte]>(tt.b)
            if ok {
                {
                    let got = va.equal_bytes(bytes_1)
                    if got != tt.want {
                        t.errorf("%d. EqualBytes = %v; want %v", i, got, tt.want)
                    }
                }
            } else {
                {
                    let got_1 = va.equal_string(assert_as<string>(tt.b))
                    if got_1 != tt.want {
                        t.errorf("%d. EqualString = %v; want %v", i, got_1, tt.want)
                    }
                }
            }
        }
        {
            let got_2 = va.equal(of(tt.b))
            if got_2 != tt.want {
                t.errorf("%d. Equal = %v; want %v", i, got_2, tt.want)
            }
        }
    }
}

export function test_byte_view_slice(t: &testing::T) {
    let tests = ([struct { in: string, from: integer, to: any, want: string }]) { struct { in: string, from: integer, to: any, want: string } { in: "abc", from: 1, to: 2, want: "b" }, struct { in: string, from: integer, to: any, want: string } { in: "abc", from: 1, want: "bc" }, struct { in: string, from: integer, to: any, want: string } { in: "abc", to: 2, want: "ab" } }
    for (i, tt) in tests {
        for v in ([ByteView]) { of((tt.in as [byte])), of(tt.in) } {
            let name = fmt::sprintf("test %d, view %+v", i, v)
            if tt.to != nil {
                v = v.slice(tt.from, assert_as<integer>(tt.to))
            } else {
                v = v.slice_from(tt.from)
            }
            if v.string() != tt.want {
                t.errorf("%s: got %q; want %q", name, v.string(), tt.want)
            }
        }
    }
}

function min(a: integer, b: integer) -> integer {
    if a < b {
        return a
    }
    return b
}

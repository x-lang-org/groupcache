// Copyright 2024 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

module filedesc

import fmt
import "google.golang.org/protobuf/encoding/protowire"
import "google.golang.org/protobuf/internal/editiondefaults"
import "google.golang.org/protobuf/internal/genid"
import "google.golang.org/protobuf/reflect/protoreflect"

let mutable defaults_cache = ({Edition: EditionFeatures})::new()

function init() {
    unmarshal_edition_defaults(editiondefaults::defaults)
}

function unmarshal_go_feature(mutable b: [byte], mutable parent: EditionFeatures) -> EditionFeatures {
    while b.length() > 0 {
        let (num, _, n) = protowire::consume_tag(b)
        b = b[n..]
        when num is {
            genid::GO_FEATURES_LEGACY_UNMARSHAL_JSON_ENUM_FIELD_NUMBER => {
                let (v, m) = protowire::consume_varint(b)
                b = b[m..]
                parent.generate_legacy_unmarshal_json = protowire::decode_bool(v)
            }
            _ => {
                panic(fmt::sprintf("unkown field number %d while unmarshalling GoFeatures", num))
            }
        }
    }
    return parent
}

function unmarshal_feature_set(mutable b: [byte], mutable parent: EditionFeatures) -> EditionFeatures {
    while b.length() > 0 {
        let (num, typ, n) = protowire::consume_tag(b)
        b = b[n..]
        when typ is {
            protowire::VARINT_TYPE => {
                let (v, m) = protowire::consume_varint(b)
                b = b[m..]
                when num is {
                    genid::FEATURE_SET_FIELD_PRESENCE_FIELD_NUMBER => {
                        parent.is_field_presence = (v == genid::FEATURE_SET_EXPLICIT_ENUM_VALUE) or (v == genid::FEATURE_SET_LEGACY_REQUIRED_ENUM_VALUE)
                        parent.is_legacy_required = v == genid::FEATURE_SET_LEGACY_REQUIRED_ENUM_VALUE
                    }
                    genid::FEATURE_SET_ENUM_TYPE_FIELD_NUMBER => {
                        parent.is_open_enum = v == genid::FEATURE_SET_OPEN_ENUM_VALUE
                    }
                    genid::FEATURE_SET_REPEATED_FIELD_ENCODING_FIELD_NUMBER => {
                        parent.is_packed = v == genid::FEATURE_SET_PACKED_ENUM_VALUE
                    }
                    genid::FEATURE_SET_UTF8_VALIDATION_FIELD_NUMBER => {
                        parent.is_utf8_validated = v == genid::FEATURE_SET_VERIFY_ENUM_VALUE
                    }
                    genid::FEATURE_SET_MESSAGE_ENCODING_FIELD_NUMBER => {
                        parent.is_delimited_encoded = v == genid::FEATURE_SET_DELIMITED_ENUM_VALUE
                    }
                    genid::FEATURE_SET_JSON_FORMAT_FIELD_NUMBER => {
                        parent.is_json_compliant = v == genid::FEATURE_SET_ALLOW_ENUM_VALUE
                    }
                    _ => {
                        panic(fmt::sprintf("unkown field number %d while unmarshalling FeatureSet", num))
                    }
                }
            }
            protowire::BYTES_TYPE => {
                let (v_1, m_1) = protowire::consume_bytes(b)
                b = b[m_1..]
                when num is {
                    genid::GO_FEATURES_LEGACY_UNMARSHAL_JSON_ENUM_FIELD_NUMBER => {
                        parent = unmarshal_go_feature(v_1, parent)
                    }
                }
            }
        }
    }
    return parent
}

function features_from_parent_desc(parent_desc: protoreflect::Descriptor) -> EditionFeatures {
    let mutable parent_fs: EditionFeatures = EditionFeatures {}
    when parent_desc is {
        &File as p => {
            parent_fs = p.l1.edition_features
        }
        &Message as p => {
            parent_fs = p.l1.edition_features
        }
        _ => {
            panic(fmt::sprintf("unknown parent type %T", parent_desc))
        }
    }
    return parent_fs
}

function unmarshal_edition_default(mutable b: [byte]) {
    let mutable ed: Edition = 0
    let mutable fs: EditionFeatures = EditionFeatures {}
    while b.length() > 0 {
        let (num, typ, n) = protowire::consume_tag(b)
        b = b[n..]
        when typ is {
            protowire::VARINT_TYPE => {
                let (v, m) = protowire::consume_varint(b)
                b = b[m..]
                when num is {
                    genid::FEATURE_SET_DEFAULTS_FEATURE_SET_EDITION_DEFAULT_EDITION_FIELD_NUMBER => {
                        ed = (v as Edition)
                    }
                }
            }
            protowire::BYTES_TYPE => {
                let (v_1, m_1) = protowire::consume_bytes(b)
                b = b[m_1..]
                when num is {
                    genid::FEATURE_SET_DEFAULTS_FEATURE_SET_EDITION_DEFAULT_FEATURES_FIELD_NUMBER => {
                        fs = unmarshal_feature_set(v_1, fs)
                    }
                }
            }
        }
    }
    defaults_cache[ed] = fs
}

function unmarshal_edition_defaults(mutable b: [byte]) {
    while b.length() > 0 {
        let (num, _, n) = protowire::consume_tag(b)
        b = b[n..]
        when num is {
            genid::FEATURE_SET_DEFAULTS_DEFAULTS_FIELD_NUMBER => {
                let (def, m) = protowire::consume_bytes(b)
                b = b[m..]
                unmarshal_edition_default(def)
            }
            genid::FEATURE_SET_DEFAULTS_MINIMUM_EDITION_FIELD_NUMBER | genid::FEATURE_SET_DEFAULTS_MAXIMUM_EDITION_FIELD_NUMBER => {
                let (_, m_1) = protowire::consume_varint(b)
                b = b[m_1..]
            }
            _ => {
                panic(fmt::sprintf("unkown field number %d while unmarshalling EditionDefault", num))
            }
        }
    }
}

function get_features_for(ed: Edition) -> EditionFeatures {
    {
        let (def, ok) = defaults_cache[ed]
        if ok {
            return def
        }
    }
    panic(fmt::sprintf("unsupported edition: %v", ed))
}

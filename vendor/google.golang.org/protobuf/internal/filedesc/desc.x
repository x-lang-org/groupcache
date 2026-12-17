// Copyright 2019 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

module filedesc

import bytes
import fmt
import sync
import sync.atomic
import "google.golang.org/protobuf/internal/descfmt"
import "google.golang.org/protobuf/internal/descopts"
import "google.golang.org/protobuf/internal/encoding/defval"
import "google.golang.org/protobuf/internal/encoding/messageset"
import "google.golang.org/protobuf/internal/genid"
import "google.golang.org/protobuf/internal/pragma"
import "google.golang.org/protobuf/internal/strs"
import "google.golang.org/protobuf/reflect/protoreflect"
import "google.golang.org/protobuf/reflect/protoregistry"

// Edition is an Enum for proto2.Edition
export type Edition = int32

// These values align with the value of Enum in descriptor.proto which allows
// direct conversion between the proto enum and this enum.
export const EDITION_UNKNOWN: Edition = 0
export const EDITION_PROTO2: Edition = 998
export const EDITION_PROTO3: Edition = 999
export const EDITION2023: Edition = 1000
export const EDITION_UNSUPPORTED: Edition = 100000

export struct File {
    private FileRaw,
    export l1: FileL1 `json:"L1"`,
    once: uint32,
    mu: sync::Mutex,
    export l2: &FileL2 `json:"L2"`,
}
export struct FileL1 {
    export syntax: protoreflect::Syntax `json:"Syntax"`,
    export edition: Edition `json:"Edition"`,
    export path: string `json:"Path"`,
    export package: protoreflect::FullName `json:"Package"`,
    export enums: Enums `json:"Enums"`,
    export messages: Messages `json:"Messages"`,
    export extensions: Extensions `json:"Extensions"`,
    export services: Services `json:"Services"`,
    export edition_features: EditionFeatures `json:"EditionFeatures"`,
}
export struct FileL2 {
    export options: () -> protoreflect::ProtoMessage `json:"Options"`,
    export imports: FileImports `json:"Imports"`,
    export locations: SourceLocations `json:"Locations"`,
}
export struct EditionFeatures {
    export is_field_presence: boolean `json:"IsFieldPresence"`,
    export is_legacy_required: boolean `json:"IsLegacyRequired"`,
    export is_open_enum: boolean `json:"IsOpenEnum"`,
    export is_packed: boolean `json:"IsPacked"`,
    export is_utf8_validated: boolean `json:"IsUTF8Validated"`,
    export is_delimited_encoded: boolean `json:"IsDelimitedEncoded"`,
    export is_json_compliant: boolean `json:"IsJSONCompliant"`,
    export generate_legacy_unmarshal_json: boolean `json:"GenerateLegacyUnmarshalJSON"`,
}

export function (fd: &File).parent_file() -> protoreflect::FileDescriptor {
    return fd
}

export function (fd: &File).parent() -> protoreflect::Descriptor {
    return nil
}

export function (fd: &File).index() -> integer {
    return 0
}

export function (fd: &File).syntax() -> protoreflect::Syntax {
    return fd.l1.syntax
}

export function (fd: &File).name() -> protoreflect::Name {
    return fd.l1.package.name()
}

export function (fd: &File).full_name() -> protoreflect::FullName {
    return fd.l1.package
}

export function (fd: &File).is_placeholder() -> boolean {
    return false
}

export function (fd: &File).options() -> protoreflect::ProtoMessage {
    {
        let f = fd.lazy_init().options
        if f != nil {
            return f()
        }
    }
    return descopts::file
}

export function (fd: &File).path() -> string {
    return fd.l1.path
}

export function (fd: &File).package() -> protoreflect::FullName {
    return fd.l1.package
}

export function (fd: &File).imports() -> protoreflect::FileImports {
    return &fd.lazy_init().imports
}

export function (fd: &File).enums() -> protoreflect::EnumDescriptors {
    return &fd.l1.enums
}

export function (fd: &File).messages() -> protoreflect::MessageDescriptors {
    return &fd.l1.messages
}

export function (fd: &File).extensions() -> protoreflect::ExtensionDescriptors {
    return &fd.l1.extensions
}

export function (fd: &File).services() -> protoreflect::ServiceDescriptors {
    return &fd.l1.services
}

export function (fd: &File).source_locations() -> protoreflect::SourceLocations {
    return &fd.lazy_init().locations
}

export function (fd: &File).format(s: fmt::State, r: character) {
    descfmt::format_desc(s, r, fd)
}

export function (fd: &File).proto_type(_: protoreflect::FileDescriptor) {
}

export function (fd: &File).proto_internal(_: pragma::DoNotImplement) {
}

function (fd: &File).lazy_init() -> &FileL2 {
    if atomic::load_uint32(&fd.once) == 0 {
        fd.lazy_init_once()
    }
    return fd.l2
}

function (fd: &File).lazy_init_once() {
    fd.mu.lock()
    if fd.l2 == nil {
        fd.lazy_raw_init()
    }
    atomic::store_uint32(&fd.once, 1)
    fd.mu.unlock()
}

// GoPackagePath is a pseudo-internal API for determining the Go package path
// that this file descriptor is declared in.
//
// WARNING: This method is exempt from the compatibility promise and may be
// removed in the future without warning.
export function (fd: &File).go_package_path() -> string {
    return fd.builder.go_package_path
}

export struct Enum {
    export Base,
    export l1: EnumL1 `json:"L1"`,
    export l2: &EnumL2 `json:"L2"`,
}
export struct EnumL1 {
    eager_values: boolean,
    export edition_features: EditionFeatures `json:"EditionFeatures"`,
}
export struct EnumL2 {
    export options: () -> protoreflect::ProtoMessage `json:"Options"`,
    export values: EnumValues `json:"Values"`,
    export reserved_names: Names `json:"ReservedNames"`,
    export reserved_ranges: EnumRanges `json:"ReservedRanges"`,
}
export struct EnumValue {
    export Base,
    export l1: EnumValueL1 `json:"L1"`,
}
export struct EnumValueL1 {
    export options: () -> protoreflect::ProtoMessage `json:"Options"`,
    export number: protoreflect::EnumNumber `json:"Number"`,
}

export function (ed: &Enum).options() -> protoreflect::ProtoMessage {
    {
        let f = ed.lazy_init().options
        if f != nil {
            return f()
        }
    }
    return descopts::enum
}

export function (ed: &Enum).values() -> protoreflect::EnumValueDescriptors {
    if ed.l1.eager_values {
        return &ed.l2.values
    }
    return &ed.lazy_init().values
}

export function (ed: &Enum).reserved_names() -> protoreflect::Names {
    return &ed.lazy_init().reserved_names
}

export function (ed: &Enum).reserved_ranges() -> protoreflect::EnumRanges {
    return &ed.lazy_init().reserved_ranges
}

export function (ed: &Enum).format(s: fmt::State, r: character) {
    descfmt::format_desc(s, r, ed)
}

export function (ed: &Enum).proto_type(_: protoreflect::EnumDescriptor) {
}

function (ed: &Enum).lazy_init() -> &EnumL2 {
    ed.l0.parent_file.lazy_init()
    return ed.l2
}

export function (ed: &EnumValue).options() -> protoreflect::ProtoMessage {
    {
        let f = ed.l1.options
        if f != nil {
            return f()
        }
    }
    return descopts::enum_value
}

export function (ed: &EnumValue).number() -> protoreflect::EnumNumber {
    return ed.l1.number
}

export function (ed: &EnumValue).format(s: fmt::State, r: character) {
    descfmt::format_desc(s, r, ed)
}

export function (ed: &EnumValue).proto_type(_: protoreflect::EnumValueDescriptor) {
}

export struct Message {
    export Base,
    export l1: MessageL1 `json:"L1"`,
    export l2: &MessageL2 `json:"L2"`,
}
export struct MessageL1 {
    export enums: Enums `json:"Enums"`,
    export messages: Messages `json:"Messages"`,
    export extensions: Extensions `json:"Extensions"`,
    export is_map_entry: boolean `json:"IsMapEntry"`,
    export is_message_set: boolean `json:"IsMessageSet"`,
    export edition_features: EditionFeatures `json:"EditionFeatures"`,
}
export struct MessageL2 {
    export options: () -> protoreflect::ProtoMessage `json:"Options"`,
    export fields: Fields `json:"Fields"`,
    export oneofs: Oneofs `json:"Oneofs"`,
    export reserved_names: Names `json:"ReservedNames"`,
    export reserved_ranges: FieldRanges `json:"ReservedRanges"`,
    export required_numbers: FieldNumbers `json:"RequiredNumbers"`,
    export extension_ranges: FieldRanges `json:"ExtensionRanges"`,
    export extension_range_options: [() -> protoreflect::ProtoMessage] `json:"ExtensionRangeOptions"`,
}
export struct Field {
    export Base,
    export l1: FieldL1 `json:"L1"`,
}
export struct FieldL1 {
    export options: () -> protoreflect::ProtoMessage `json:"Options"`,
    export number: protoreflect::FieldNumber `json:"Number"`,
    export cardinality: protoreflect::Cardinality `json:"Cardinality"`,
    export kind: protoreflect::Kind `json:"Kind"`,
    export string_name: StringName `json:"StringName"`,
    export is_proto3_optional: boolean `json:"IsProto3Optional"`,
    export is_weak: boolean `json:"IsWeak"`,
    export has_packed: boolean `json:"HasPacked"`,
    export is_packed: boolean `json:"IsPacked"`,
    export has_enforce_utf8: boolean `json:"HasEnforceUTF8"`,
    export enforce_utf8: boolean `json:"EnforceUTF8"`,
    export default: DefaultValue `json:"Default"`,
    export containing_oneof: protoreflect::OneofDescriptor `json:"ContainingOneof"`,
    export enum: protoreflect::EnumDescriptor `json:"Enum"`,
    export message: protoreflect::MessageDescriptor `json:"Message"`,
    export edition_features: EditionFeatures `json:"EditionFeatures"`,
}
export struct Oneof {
    export Base,
    export l1: OneofL1 `json:"L1"`,
}
export struct OneofL1 {
    export options: () -> protoreflect::ProtoMessage `json:"Options"`,
    export fields: OneofFields `json:"Fields"`,
    export edition_features: EditionFeatures `json:"EditionFeatures"`,
}

export function (md: &Message).options() -> protoreflect::ProtoMessage {
    {
        let f = md.lazy_init().options
        if f != nil {
            return f()
        }
    }
    return descopts::message
}

export function (md: &Message).is_map_entry() -> boolean {
    return md.l1.is_map_entry
}

export function (md: &Message).fields() -> protoreflect::FieldDescriptors {
    return &md.lazy_init().fields
}

export function (md: &Message).oneofs() -> protoreflect::OneofDescriptors {
    return &md.lazy_init().oneofs
}

export function (md: &Message).reserved_names() -> protoreflect::Names {
    return &md.lazy_init().reserved_names
}

export function (md: &Message).reserved_ranges() -> protoreflect::FieldRanges {
    return &md.lazy_init().reserved_ranges
}

export function (md: &Message).required_numbers() -> protoreflect::FieldNumbers {
    return &md.lazy_init().required_numbers
}

export function (md: &Message).extension_ranges() -> protoreflect::FieldRanges {
    return &md.lazy_init().extension_ranges
}

export function (md: &Message).extension_range_options(i: integer) -> protoreflect::ProtoMessage {
    {
        let f = md.lazy_init().extension_range_options[i]
        if f != nil {
            return f()
        }
    }
    return descopts::extension_range
}

export function (md: &Message).enums() -> protoreflect::EnumDescriptors {
    return &md.l1.enums
}

export function (md: &Message).messages() -> protoreflect::MessageDescriptors {
    return &md.l1.messages
}

export function (md: &Message).extensions() -> protoreflect::ExtensionDescriptors {
    return &md.l1.extensions
}

export function (md: &Message).proto_type(_: protoreflect::MessageDescriptor) {
}

export function (md: &Message).format(s: fmt::State, r: character) {
    descfmt::format_desc(s, r, md)
}

function (md: &Message).lazy_init() -> &MessageL2 {
    md.l0.parent_file.lazy_init()
    return md.l2
}

// IsMessageSet is a pseudo-internal API for checking whether a message
// should serialize in the proto1 message format.
//
// WARNING: This method is exempt from the compatibility promise and may be
// removed in the future without warning.
export function (md: &Message).is_message_set() -> boolean {
    return md.l1.is_message_set
}

export function (fd: &Field).options() -> protoreflect::ProtoMessage {
    {
        let f = fd.l1.options
        if f != nil {
            return f()
        }
    }
    return descopts::field
}

export function (fd: &Field).number() -> protoreflect::FieldNumber {
    return fd.l1.number
}

export function (fd: &Field).cardinality() -> protoreflect::Cardinality {
    return fd.l1.cardinality
}

export function (fd: &Field).kind() -> protoreflect::Kind {
    return fd.l1.kind
}

export function (fd: &Field).has_json_name() -> boolean {
    return fd.l1.string_name.has_json
}

export function (fd: &Field).json_name() -> string {
    return fd.l1.string_name.get_json(fd)
}

export function (fd: &Field).text_name() -> string {
    return fd.l1.string_name.get_text(fd)
}

export function (fd: &Field).has_presence() -> boolean {
    if fd.l1.cardinality == protoreflect::REPEATED {
        return false
    }
    let explicit_field_presence = (fd.syntax() == protoreflect::EDITIONS) and fd.l1.edition_features.is_field_presence
    return (fd.syntax() == protoreflect::PROTO2) or explicit_field_presence or (fd.l1.message != nil) or (fd.l1.containing_oneof != nil)
}

export function (fd: &Field).has_optional_keyword() -> boolean {
    return ((fd.l0.parent_file.l1.syntax == protoreflect::PROTO2) and (fd.l1.cardinality == protoreflect::OPTIONAL) and (fd.l1.containing_oneof == nil)) or fd.l1.is_proto3_optional
}

export function (fd: &Field).is_packed() -> boolean {
    if fd.l1.cardinality != protoreflect::REPEATED {
        return false
    }
    when fd.l1.kind is {
        protoreflect::STRING_KIND | protoreflect::BYTES_KIND | protoreflect::MESSAGE_KIND | protoreflect::GROUP_KIND => {
            return false
        }
    }
    if fd.l0.parent_file.l1.syntax == protoreflect::EDITIONS {
        return fd.l1.edition_features.is_packed
    }
    if fd.l0.parent_file.l1.syntax == protoreflect::PROTO3 {
        return not fd.l1.has_packed or fd.l1.is_packed
    }
    return fd.l1.is_packed
}

export function (fd: &Field).is_extension() -> boolean {
    return false
}

export function (fd: &Field).is_weak() -> boolean {
    return fd.l1.is_weak
}

export function (fd: &Field).is_list() -> boolean {
    return (fd.cardinality() == protoreflect::REPEATED) and not fd.is_map()
}

export function (fd: &Field).is_map() -> boolean {
    return (fd.message() != nil) and fd.message().is_map_entry()
}

export function (fd: &Field).map_key() -> protoreflect::FieldDescriptor {
    if not fd.is_map() {
        return nil
    }
    return fd.message().fields().by_number(genid::MAP_ENTRY_KEY_FIELD_NUMBER)
}

export function (fd: &Field).map_value() -> protoreflect::FieldDescriptor {
    if not fd.is_map() {
        return nil
    }
    return fd.message().fields().by_number(genid::MAP_ENTRY_VALUE_FIELD_NUMBER)
}

export function (fd: &Field).has_default() -> boolean {
    return fd.l1.default.has
}

export function (fd: &Field).default() -> protoreflect::Value {
    return fd.l1.default.get_1(fd)
}

export function (fd: &Field).default_enum_value() -> protoreflect::EnumValueDescriptor {
    return fd.l1.default.enum
}

export function (fd: &Field).containing_oneof() -> protoreflect::OneofDescriptor {
    return fd.l1.containing_oneof
}

export function (fd: &Field).containing_message() -> protoreflect::MessageDescriptor {
    return assert_as<protoreflect::MessageDescriptor>(fd.l0.parent)
}

export function (fd: &Field).enum() -> protoreflect::EnumDescriptor {
    return fd.l1.enum
}

export function (fd: &Field).message() -> protoreflect::MessageDescriptor {
    if fd.l1.is_weak {
        {
            let (d, _) = protoregistry::global_files.find_descriptor_by_name(fd.l1.message.full_name())
            if d != nil {
                return assert_as<protoreflect::MessageDescriptor>(d)
            }
        }
    }
    return fd.l1.message
}

export function (fd: &Field).format(s: fmt::State, r: character) {
    descfmt::format_desc(s, r, fd)
}

export function (fd: &Field).proto_type(_: protoreflect::FieldDescriptor) {
}

// EnforceUTF8 is a pseudo-internal API to determine whether to enforce UTF-8
// validation for the string field. This exists for Google-internal use only
// since proto3 did not enforce UTF-8 validity prior to the open-source release.
// If this method does not exist, the default is to enforce valid UTF-8.
//
// WARNING: This method is exempt from the compatibility promise and may be
// removed in the future without warning.
export function (fd: &Field).enforce_utf8() -> boolean {
    if fd.l0.parent_file.l1.syntax == protoreflect::EDITIONS {
        return fd.l1.edition_features.is_utf8_validated
    }
    if fd.l1.has_enforce_utf8 {
        return fd.l1.enforce_utf8
    }
    return fd.l0.parent_file.l1.syntax == protoreflect::PROTO3
}

export function (od: &Oneof).is_synthetic() -> boolean {
    return (od.l0.parent_file.l1.syntax == protoreflect::PROTO3) and (od.l1.fields.list.length() == 1) and od.l1.fields.list[0].has_optional_keyword()
}

export function (od: &Oneof).options() -> protoreflect::ProtoMessage {
    {
        let f = od.l1.options
        if f != nil {
            return f()
        }
    }
    return descopts::oneof
}

export function (od: &Oneof).fields() -> protoreflect::FieldDescriptors {
    return &od.l1.fields
}

export function (od: &Oneof).format(s: fmt::State, r: character) {
    descfmt::format_desc(s, r, od)
}

export function (od: &Oneof).proto_type(_: protoreflect::OneofDescriptor) {
}

export struct Extension {
    export Base,
    export l1: ExtensionL1 `json:"L1"`,
    export l2: &ExtensionL2 `json:"L2"`,
}
export struct ExtensionL1 {
    export number: protoreflect::FieldNumber `json:"Number"`,
    export extendee: protoreflect::MessageDescriptor `json:"Extendee"`,
    export cardinality: protoreflect::Cardinality `json:"Cardinality"`,
    export kind: protoreflect::Kind `json:"Kind"`,
    export edition_features: EditionFeatures `json:"EditionFeatures"`,
}
export struct ExtensionL2 {
    export options: () -> protoreflect::ProtoMessage `json:"Options"`,
    export string_name: StringName `json:"StringName"`,
    export is_proto3_optional: boolean `json:"IsProto3Optional"`,
    export is_packed: boolean `json:"IsPacked"`,
    export default: DefaultValue `json:"Default"`,
    export enum: protoreflect::EnumDescriptor `json:"Enum"`,
    export message: protoreflect::MessageDescriptor `json:"Message"`,
}

export function (xd: &Extension).options() -> protoreflect::ProtoMessage {
    {
        let f = xd.lazy_init().options
        if f != nil {
            return f()
        }
    }
    return descopts::field
}

export function (xd: &Extension).number() -> protoreflect::FieldNumber {
    return xd.l1.number
}

export function (xd: &Extension).cardinality() -> protoreflect::Cardinality {
    return xd.l1.cardinality
}

export function (xd: &Extension).kind() -> protoreflect::Kind {
    return xd.l1.kind
}

export function (xd: &Extension).has_json_name() -> boolean {
    return xd.lazy_init().string_name.has_json
}

export function (xd: &Extension).json_name() -> string {
    return xd.lazy_init().string_name.get_json(xd)
}

export function (xd: &Extension).text_name() -> string {
    return xd.lazy_init().string_name.get_text(xd)
}

export function (xd: &Extension).has_presence() -> boolean {
    return xd.l1.cardinality != protoreflect::REPEATED
}

export function (xd: &Extension).has_optional_keyword() -> boolean {
    return ((xd.l0.parent_file.l1.syntax == protoreflect::PROTO2) and (xd.l1.cardinality == protoreflect::OPTIONAL)) or xd.lazy_init().is_proto3_optional
}

export function (xd: &Extension).is_packed() -> boolean {
    return xd.lazy_init().is_packed
}

export function (xd: &Extension).is_extension() -> boolean {
    return true
}

export function (xd: &Extension).is_weak() -> boolean {
    return false
}

export function (xd: &Extension).is_list() -> boolean {
    return xd.cardinality() == protoreflect::REPEATED
}

export function (xd: &Extension).is_map() -> boolean {
    return false
}

export function (xd: &Extension).map_key() -> protoreflect::FieldDescriptor {
    return nil
}

export function (xd: &Extension).map_value() -> protoreflect::FieldDescriptor {
    return nil
}

export function (xd: &Extension).has_default() -> boolean {
    return xd.lazy_init().default.has
}

export function (xd: &Extension).default() -> protoreflect::Value {
    return xd.lazy_init().default.get_1(xd)
}

export function (xd: &Extension).default_enum_value() -> protoreflect::EnumValueDescriptor {
    return xd.lazy_init().default.enum
}

export function (xd: &Extension).containing_oneof() -> protoreflect::OneofDescriptor {
    return nil
}

export function (xd: &Extension).containing_message() -> protoreflect::MessageDescriptor {
    return xd.l1.extendee
}

export function (xd: &Extension).enum() -> protoreflect::EnumDescriptor {
    return xd.lazy_init().enum
}

export function (xd: &Extension).message() -> protoreflect::MessageDescriptor {
    return xd.lazy_init().message
}

export function (xd: &Extension).format(s: fmt::State, r: character) {
    descfmt::format_desc(s, r, xd)
}

export function (xd: &Extension).proto_type(_: protoreflect::FieldDescriptor) {
}

export function (xd: &Extension).proto_internal(_: pragma::DoNotImplement) {
}

function (xd: &Extension).lazy_init() -> &ExtensionL2 {
    xd.l0.parent_file.lazy_init()
    return xd.l2
}

export struct Service {
    export Base,
    export l1: ServiceL1 `json:"L1"`,
    export l2: &ServiceL2 `json:"L2"`,
}
export struct ServiceL1 {
}
export struct ServiceL2 {
    export options: () -> protoreflect::ProtoMessage `json:"Options"`,
    export methods: Methods `json:"Methods"`,
}
export struct Method {
    export Base,
    export l1: MethodL1 `json:"L1"`,
}
export struct MethodL1 {
    export options: () -> protoreflect::ProtoMessage `json:"Options"`,
    export input: protoreflect::MessageDescriptor `json:"Input"`,
    export output: protoreflect::MessageDescriptor `json:"Output"`,
    export is_streaming_client: boolean `json:"IsStreamingClient"`,
    export is_streaming_server: boolean `json:"IsStreamingServer"`,
}

export function (sd: &Service).options() -> protoreflect::ProtoMessage {
    {
        let f = sd.lazy_init().options
        if f != nil {
            return f()
        }
    }
    return descopts::service
}

export function (sd: &Service).methods() -> protoreflect::MethodDescriptors {
    return &sd.lazy_init().methods
}

export function (sd: &Service).format(s: fmt::State, r: character) {
    descfmt::format_desc(s, r, sd)
}

export function (sd: &Service).proto_type(_: protoreflect::ServiceDescriptor) {
}

export function (sd: &Service).proto_internal(_: pragma::DoNotImplement) {
}

function (sd: &Service).lazy_init() -> &ServiceL2 {
    sd.l0.parent_file.lazy_init()
    return sd.l2
}

export function (md: &Method).options() -> protoreflect::ProtoMessage {
    {
        let f = md.l1.options
        if f != nil {
            return f()
        }
    }
    return descopts::method
}

export function (md: &Method).input() -> protoreflect::MessageDescriptor {
    return md.l1.input
}

export function (md: &Method).output() -> protoreflect::MessageDescriptor {
    return md.l1.output
}

export function (md: &Method).is_streaming_client() -> boolean {
    return md.l1.is_streaming_client
}

export function (md: &Method).is_streaming_server() -> boolean {
    return md.l1.is_streaming_server
}

export function (md: &Method).format(s: fmt::State, r: character) {
    descfmt::format_desc(s, r, md)
}

export function (md: &Method).proto_type(_: protoreflect::MethodDescriptor) {
}

export function (md: &Method).proto_internal(_: pragma::DoNotImplement) {
}

// Surrogate files are can be used to create standalone descriptors
// where the syntax is only information derived from the parent file.
export let surrogate_proto2 = &File { l1: FileL1 { syntax: protoreflect::PROTO2 }, l2: &FileL2 {} }
export let surrogate_proto3 = &File { l1: FileL1 { syntax: protoreflect::PROTO3 }, l2: &FileL2 {} }

export struct Base {
    export l0: BaseL0 `json:"L0"`,
}
export struct BaseL0 {
    export full_name: protoreflect::FullName `json:"FullName"`,
    export parent_file: &File `json:"ParentFile"`,
    export parent: protoreflect::Descriptor `json:"Parent"`,
    export index: integer `json:"Index"`,
}

export function (d: &Base).name() -> protoreflect::Name {
    return d.l0.full_name.name()
}

export function (d: &Base).full_name() -> protoreflect::FullName {
    return d.l0.full_name
}

export function (d: &Base).parent_file() -> protoreflect::FileDescriptor {
    if (d.l0.parent_file == surrogate_proto2) or (d.l0.parent_file == surrogate_proto3) {
        return nil
    }
    return d.l0.parent_file
}

export function (d: &Base).parent() -> protoreflect::Descriptor {
    return d.l0.parent
}

export function (d: &Base).index() -> integer {
    return d.l0.index
}

export function (d: &Base).syntax() -> protoreflect::Syntax {
    return d.l0.parent_file.syntax()
}

export function (d: &Base).is_placeholder() -> boolean {
    return false
}

export function (d: &Base).proto_internal(_: pragma::DoNotImplement) {
}

struct StringName {
    has_json: boolean,
    once: sync::Once,
    name_json: string,
    name_text: string,
}

// InitJSON initializes the name. It is exported for use by other internal packages.
export function (mutable s: &StringName).init_json(name: string) {
    s.has_json = true
    s.name_json = name
}

function (mutable s: &StringName).lazy_init(fd: protoreflect::FieldDescriptor) -> &StringName {
    s.once.do(function() {
        if fd.is_extension() {
            let mutable name: string = ""
            if messageset::is_message_set_extension(fd) {
                name = (("[" + fd.full_name().parent() + "]") as string)
            } else {
                name = (("[" + fd.full_name() + "]") as string)
            }
            s.name_json = name
            s.name_text = name
        } else {
            if not s.has_json {
                s.name_json = strs::json_camel_case((fd.name() as string))
            }
            s.name_text = (fd.name() as string)
            if fd.kind() == protoreflect::GROUP_KIND {
                s.name_text = (fd.message().name() as string)
            }
        }
    })
    return s
}

function (s: &StringName).get_json(fd: protoreflect::FieldDescriptor) -> string {
    return s.lazy_init(fd).name_json
}

function (s: &StringName).get_text(fd: protoreflect::FieldDescriptor) -> string {
    return s.lazy_init(fd).name_text
}

export function default_value(v: protoreflect::Value, ev: protoreflect::EnumValueDescriptor) -> DefaultValue {
    let mutable dv = DefaultValue { has: v.is_valid(), val: v, enum: ev }
    {
        let (b, ok) = try_as<[byte]>(v.interface())
        if ok {
            dv.bytes = (nil as [byte]).extend(b)
        }
    }
    return dv
}

function unmarshal_default(b: [byte], k: protoreflect::Kind, pf: &File, ed: protoreflect::EnumDescriptor) -> DefaultValue {
    let mutable evs: protoreflect::EnumValueDescriptors = nil
    if k == protoreflect::ENUM_KIND {
        {
            let (e, ok) = try_as<&Enum>(ed)
            if ok and (e.l0.parent_file == pf) {
                evs = &e.l2.values
            } else {
                evs = ed.values()
            }
        }
        if ed.is_placeholder() and (b as protoreflect::Name).is_valid() {
            let v = protoreflect::value_of_enum(0)
            let ev = (ed.full_name().parent().append((b as protoreflect::Name)) as PlaceholderEnumValue)
            return default_value(v, ev)
        }
    }
    let (v_1, ev_1, err) = defval::unmarshal((b as string), k, evs, defval::DESCRIPTOR)
    if err != nil {
        panic(err)
    }
    return default_value(v_1, ev_1)
}

struct DefaultValue {
    has: boolean,
    val: protoreflect::Value,
    enum: protoreflect::EnumValueDescriptor,
    bytes: [byte],
}

function (dv: &DefaultValue).get_1(fd: protoreflect::FieldDescriptor) -> protoreflect::Value {
    if not dv.has {
        if fd.cardinality() == protoreflect::REPEATED {
            return protoreflect::Value {}
        }
        when fd.kind() is {
            protoreflect::BOOL_KIND => {
                return protoreflect::value_of_bool(false)
            }
            protoreflect::INT32_KIND | protoreflect::SINT32_KIND | protoreflect::SFIXED32_KIND => {
                return protoreflect::value_of_int32(0)
            }
            protoreflect::INT64_KIND | protoreflect::SINT64_KIND | protoreflect::SFIXED64_KIND => {
                return protoreflect::value_of_int64(0)
            }
            protoreflect::UINT32_KIND | protoreflect::FIXED32_KIND => {
                return protoreflect::value_of_uint32(0)
            }
            protoreflect::UINT64_KIND | protoreflect::FIXED64_KIND => {
                return protoreflect::value_of_uint64(0)
            }
            protoreflect::FLOAT_KIND => {
                return protoreflect::value_of_float32(0)
            }
            protoreflect::DOUBLE_KIND => {
                return protoreflect::value_of_float64(0)
            }
            protoreflect::STRING_KIND => {
                return protoreflect::value_of_string("")
            }
            protoreflect::BYTES_KIND => {
                return protoreflect::value_of_bytes(nil)
            }
            protoreflect::ENUM_KIND => {
                {
                    let evs = fd.enum().values()
                    if evs.len() > 0 {
                        return protoreflect::value_of_enum(evs.get(0).number())
                    }
                }
                return protoreflect::value_of_enum(0)
            }
        }
    }
    if (dv.bytes.length() > 0) and not bytes::equal(dv.bytes, dv.val.bytes()) {
        panic(fmt::sprintf("detected mutation on the default bytes for %v", fd.full_name()))
    }
    return dv.val
}

// Copyright 2019 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

// Package protoiface contains types referenced or implemented by messages.
//
// WARNING: This package should only be imported by message implementations.
// The functionality found in this package should be accessed through
// higher-level abstractions provided by the proto package.

module protoiface

import "google.golang.org/protobuf/internal/pragma"
import "google.golang.org/protobuf/reflect/protoreflect"

// Methods is a set of optional fast-path implementations of various operations.
export alias Methods = struct { export pragma::NoUnkeyedLiterals, export flags: SupportFlags `json:"Flags"`, export size: (SizeInput) -> SizeOutput `json:"Size"`, export marshal: (MarshalInput) -> (MarshalOutput, Error) `json:"Marshal"`, export unmarshal: (UnmarshalInput) -> (UnmarshalOutput, Error) `json:"Unmarshal"`, export merge: (MergeInput) -> MergeOutput `json:"Merge"`, export check_initialized: (CheckInitializedInput) -> (CheckInitializedOutput, Error) `json:"CheckInitialized"` }

// SupportFlags indicate support for optional features.
export alias SupportFlags = uint64

// SupportMarshalDeterministic reports whether MarshalOptions.Deterministic is supported.
export const SUPPORT_MARSHAL_DETERMINISTIC: SupportFlags = 1 << 0
// SupportUnmarshalDiscardUnknown reports whether UnmarshalOptions.DiscardUnknown is supported.
export const SUPPORT_UNMARSHAL_DISCARD_UNKNOWN: SupportFlags = 1 << 1

// SizeInput is input to the Size method.
export alias SizeInput = struct { export pragma::NoUnkeyedLiterals, export message: protoreflect::Message `json:"Message"`, export flags: MarshalInputFlags `json:"Flags"` }

// SizeOutput is output from the Size method.
export alias SizeOutput = struct { export pragma::NoUnkeyedLiterals, export size: integer `json:"Size"` }

// MarshalInput is input to the Marshal method.
export alias MarshalInput = struct { export pragma::NoUnkeyedLiterals, export message: protoreflect::Message `json:"Message"`, export buf: [byte] `json:"Buf"`, export flags: MarshalInputFlags `json:"Flags"` }

// MarshalOutput is output from the Marshal method.
export alias MarshalOutput = struct { export pragma::NoUnkeyedLiterals, export buf: [byte] `json:"Buf"` }

// MarshalInputFlags configure the marshaler.
// Most flags correspond to fields in proto.MarshalOptions.
export alias MarshalInputFlags = uint8

export const MARSHAL_DETERMINISTIC: MarshalInputFlags = 1 << 0
export const MARSHAL_USE_CACHED_SIZE: MarshalInputFlags = 1 << 1

// UnmarshalInput is input to the Unmarshal method.
export alias UnmarshalInput = struct { export pragma::NoUnkeyedLiterals, export message: protoreflect::Message `json:"Message"`, export buf: [byte] `json:"Buf"`, export flags: UnmarshalInputFlags `json:"Flags"`, export resolver: interface { function find_extension_by_name(field: protoreflect::FullName) -> (protoreflect::ExtensionType, Error); function find_extension_by_number(message: protoreflect::FullName, field: protoreflect::FieldNumber) -> (protoreflect::ExtensionType, Error) } `json:"Resolver"`, export depth: integer `json:"Depth"` }

// UnmarshalOutput is output from the Unmarshal method.
export alias UnmarshalOutput = struct { export pragma::NoUnkeyedLiterals, export flags: UnmarshalOutputFlags `json:"Flags"` }

// UnmarshalInputFlags configure the unmarshaler.
// Most flags correspond to fields in proto.UnmarshalOptions.
export alias UnmarshalInputFlags = uint8

export const UNMARSHAL_DISCARD_UNKNOWN: UnmarshalInputFlags = 1 << 0

// UnmarshalOutputFlags are output from the Unmarshal method.
export alias UnmarshalOutputFlags = uint8

// UnmarshalInitialized may be set on return if all required fields are known to be set.
// If unset, then it does not necessarily indicate that the message is uninitialized,
// only that its status could not be confirmed.
export const UNMARSHAL_INITIALIZED: UnmarshalOutputFlags = 1 << 0

// MergeInput is input to the Merge method.
export alias MergeInput = struct { export pragma::NoUnkeyedLiterals, export source: protoreflect::Message `json:"Source"`, export destination: protoreflect::Message `json:"Destination"` }

// MergeOutput is output from the Merge method.
export alias MergeOutput = struct { export pragma::NoUnkeyedLiterals, export flags: MergeOutputFlags `json:"Flags"` }

// MergeOutputFlags are output from the Merge method.
export alias MergeOutputFlags = uint8

// MergeComplete reports whether the merge was performed.
// If unset, the merger must have made no changes to the destination.
export const MERGE_COMPLETE: MergeOutputFlags = 1 << 0

// CheckInitializedInput is input to the CheckInitialized method.
export alias CheckInitializedInput = struct { export pragma::NoUnkeyedLiterals, export message: protoreflect::Message `json:"Message"` }

// CheckInitializedOutput is output from the CheckInitialized method.
export alias CheckInitializedOutput = struct { export pragma::NoUnkeyedLiterals }

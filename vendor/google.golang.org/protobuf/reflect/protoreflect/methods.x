// Copyright 2020 The Go Authors. All rights reserved.
// Use of this source code is governed by a BSD-style
// license that can be found in the LICENSE file.

module protoreflect

import "google.golang.org/protobuf/internal/pragma"

// The following types are used by the fast-path Message.ProtoMethods method.
//
// To avoid polluting the public protoreflect API with types used only by
// low-level implementations, the canonical definitions of these types are
// in the runtime/protoiface package. The definitions here and in protoiface
// must be kept in sync.
alias Methods = struct { export pragma::NoUnkeyedLiterals, export flags: SupportFlags `json:"Flags"`, export size: (SizeInput) -> SizeOutput `json:"Size"`, export marshal: (MarshalInput) -> (MarshalOutput, Error) `json:"Marshal"`, export unmarshal: (UnmarshalInput) -> (UnmarshalOutput, Error) `json:"Unmarshal"`, export merge: (MergeInput) -> MergeOutput `json:"Merge"`, export check_initialized: (CheckInitializedInput) -> (CheckInitializedOutput, Error) `json:"CheckInitialized"` }
alias SupportFlags = uint64
alias SizeInput = struct { export pragma::NoUnkeyedLiterals, export message: Message `json:"Message"`, export flags: uint8 `json:"Flags"` }
alias SizeOutput = struct { export pragma::NoUnkeyedLiterals, export size: integer `json:"Size"` }
alias MarshalInput = struct { export pragma::NoUnkeyedLiterals, export message: Message `json:"Message"`, export buf: [byte] `json:"Buf"`, export flags: uint8 `json:"Flags"` }
alias MarshalOutput = struct { export pragma::NoUnkeyedLiterals, export buf: [byte] `json:"Buf"` }
alias UnmarshalInput = struct { export pragma::NoUnkeyedLiterals, export message: Message `json:"Message"`, export buf: [byte] `json:"Buf"`, export flags: uint8 `json:"Flags"`, export resolver: interface { function find_extension_by_name(field: FullName) -> (ExtensionType, Error); function find_extension_by_number(message: FullName, field: FieldNumber) -> (ExtensionType, Error) } `json:"Resolver"`, export depth: integer `json:"Depth"` }
alias UnmarshalOutput = struct { export pragma::NoUnkeyedLiterals, export flags: uint8 `json:"Flags"` }
alias MergeInput = struct { export pragma::NoUnkeyedLiterals, export source: Message `json:"Source"`, export destination: Message `json:"Destination"` }
alias MergeOutput = struct { export pragma::NoUnkeyedLiterals, export flags: uint8 `json:"Flags"` }
alias CheckInitializedInput = struct { export pragma::NoUnkeyedLiterals, export message: Message `json:"Message"` }
alias CheckInitializedOutput = struct { export pragma::NoUnkeyedLiterals }

//! Package-owned ABI wrapper over a vendored third-party C library.
//! The exported surface stays small and generator-friendly even though the
//! implementation below consumes `cJSON` through `@cImport`.

const probe = @import("probe.zig");

pub const abi = struct {
    /// Result status from parsing JSON text.
    pub const JsonProbeStatus = enum(c_int) {
        /// Parsing succeeded.
        ok = 0,
        /// The input buffer was empty.
        empty_input = 1,
        /// `cJSON` rejected the input as invalid JSON.
        invalid_json = 2,
    };

    /// Canonical value kind observed for a node.
    pub const JsonValueKind = enum(c_int) {
        /// No JSON value could be classified.
        invalid = 0,
        /// Object value.
        object = 1,
        /// Array value.
        array = 2,
        /// String value.
        string = 3,
        /// Number value.
        number = 4,
        /// Boolean value.
        boolean = 5,
        /// Null value.
        null_value = 6,
    };

    /// Aggregate statistics about a parsed JSON document.
    pub const JsonProbeResult = extern struct {
        /// Parse status for the provided bytes.
        status: JsonProbeStatus,
        /// Kind of the root JSON value.
        root_kind: JsonValueKind,
        /// Number of direct children on the root object or array.
        top_level_length: u32,
        /// Number of object nodes in the parsed tree.
        object_count: u32,
        /// Number of array nodes in the parsed tree.
        array_count: u32,
        /// Number of string nodes in the parsed tree.
        string_count: u32,
        /// Number of numeric nodes in the parsed tree.
        number_count: u32,
        /// Number of boolean nodes in the parsed tree.
        bool_count: u32,
        /// Number of null nodes in the parsed tree.
        null_count: u32,
        /// Total UTF-8 byte length of all object keys.
        total_key_bytes: u64,
        /// Total UTF-8 byte length of all string values.
        total_string_bytes: u64,
        /// Maximum node depth reached while traversing the tree.
        max_depth: u32,
    };
};

pub fn probeJson(data: [*]const u8, len: usize) abi.JsonProbeResult {
    return probe.probeJson(data, len);
}

pub fn rootObjectHasKey(
    data: [*]const u8,
    len: usize,
    key_data: [*]const u8,
    key_len: usize,
) bool {
    return probe.rootObjectHasKey(data, len, key_data, key_len);
}

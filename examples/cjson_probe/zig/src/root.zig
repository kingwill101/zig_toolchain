//! Vendored cJSON example ABI surface.
//! Root imports a namespaced API module so the bindings generator traverses it.

const api = @import("api.zig");

comptime {
    _ = api;
}

/// Parses JSON with vendored `cJSON` and returns aggregate document stats.
pub export fn probe_json(
    /// Pointer to the first UTF-8 byte in the JSON payload.
    data: [*]const u8,
    /// Number of readable bytes at `data`.
    len: usize,
) api.abi.JsonProbeResult {
    return api.probeJson(data, len);
}

/// Returns whether the root JSON object contains `key_data[0..key_len]`.
pub export fn root_object_has_key(
    /// Pointer to the first UTF-8 byte in the JSON payload.
    data: [*]const u8,
    /// Number of readable bytes at `data`.
    len: usize,
    /// Pointer to the key bytes to search for.
    key_data: [*]const u8,
    /// Number of readable bytes at `key_data`.
    key_len: usize,
) bool {
    return api.rootObjectHasKey(data, len, key_data, key_len);
}

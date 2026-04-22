const abi = @import("abi.zig");
const probe = @import("probe.zig");

/// Probes common image headers without fully decoding the image payload.
pub export fn probe_image(
    /// Pointer to the first byte of the image data.
    data: [*]const u8,
    /// Number of readable bytes at `data`.
    len: usize,
) abi.ProbeResult {
    return probe.probeImage(data, len);
}

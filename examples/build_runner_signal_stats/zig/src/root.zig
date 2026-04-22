//! Dedicated build_runner example ABI surface.
//! Exported functions stay small while implementation lives in imported files.

const api = @import("api.zig").api;
const abi = @import("abi.zig");

/// Mutable clip threshold read by the exported summary routine.
pub export var default_clip_threshold: f32 = 0.95;

/// Creates a pointer-length signal view.
pub export fn make_window(
    /// Pointer to the first sample.
    data: [*]const f32,
    /// Number of readable samples.
    len: usize,
    /// Sampling rate used to capture the window.
    sample_rate_hz: f32,
) abi.SampleWindow {
    return api.makeWindow(data, len, sample_rate_hz);
}

/// Summarizes a signal window using the current clip threshold.
pub export fn summarize_window(
    /// Borrowed signal view to summarize.
    window: abi.SampleWindow,
) abi.StatsSummary {
    api.default_clip_threshold = default_clip_threshold;
    return api.summarizeWindow(window);
}

/// Finds the largest-magnitude sample index.
pub export fn peak_index(
    /// Pointer to the first sample.
    data: [*]const f32,
    /// Number of readable samples.
    len: usize,
) usize {
    return api.peakIndex(data, len);
}

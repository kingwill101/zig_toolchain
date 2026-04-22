//! Signal-analysis helpers imported into the root ABI surface.
//! This file exists so the build_runner example exercises imported modules too.

const abi = @import("abi.zig");
const signal = @import("signal.zig");

pub const api = struct {
    /// Mutable clip threshold read by the exported summary routine.
    pub var default_clip_threshold: f32 = 0.95;

    /// Creates a pointer-length signal view.
    pub fn makeWindow(
        data: [*]const f32,
        len: usize,
        sample_rate_hz: f32,
    ) abi.SampleWindow {
        return signal.makeWindow(data, len, sample_rate_hz);
    }

    /// Summarizes a signal window using the current clip threshold.
    pub fn summarizeWindow(window: abi.SampleWindow) abi.StatsSummary {
        return signal.summarizeWindow(window, default_clip_threshold);
    }

    /// Finds the largest-magnitude sample index.
    pub fn peakIndex(data: [*]const f32, len: usize) usize {
        return signal.peakIndex(data, len);
    }
};

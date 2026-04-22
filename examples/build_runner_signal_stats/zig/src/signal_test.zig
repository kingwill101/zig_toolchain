const std = @import("std");
const root = @import("root.zig");
const abi = @import("abi.zig");

test "summarize_window reports rising signals" {
    root.default_clip_threshold = 0.95;

    const samples = [_]f32{ 0.1, 0.2, 0.4, 0.8 };
    const summary = root.summarize_window(root.make_window(&samples, samples.len, 48_000));

    try std.testing.expectEqual(@as(u32, 4), summary.count);
    try std.testing.expectApproxEqAbs(@as(f32, 0.1), summary.min, 0.0001);
    try std.testing.expectApproxEqAbs(@as(f32, 0.8), summary.max, 0.0001);
    try std.testing.expectApproxEqAbs(@as(f32, 0.375), summary.mean, 0.0001);
    try std.testing.expectApproxEqAbs(@as(f32, 0.460977), summary.rms, 0.0001);
    try std.testing.expectEqual(abi.Trend.rising, summary.trend);
    try std.testing.expect(!summary.clipped);
}

test "peak_index returns the largest absolute sample index" {
    const samples = [_]f32{ 0.1, -0.2, 0.4, -0.9, 0.3 };
    try std.testing.expectEqual(@as(usize, 3), root.peak_index(&samples, samples.len));
}

test "summarize_window marks clipped windows" {
    root.default_clip_threshold = 0.5;

    const samples = [_]f32{ 0.1, 0.55, 0.2, -0.45 };
    const summary = root.summarize_window(root.make_window(&samples, samples.len, 44_100));

    try std.testing.expect(summary.clipped);
}

test "summarize_window detects volatile windows" {
    root.default_clip_threshold = 0.95;

    const samples = [_]f32{ 0.1, 0.8, 0.2, 0.9, 0.3 };
    const summary = root.summarize_window(root.make_window(&samples, samples.len, 44_100));

    try std.testing.expectEqual(abi.Trend.volatile_signal, summary.trend);
}

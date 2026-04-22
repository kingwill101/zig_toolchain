const std = @import("std");
const abi = @import("abi.zig");

pub fn makeWindow(
    data: [*]const f32,
    len: usize,
    sample_rate_hz: f32,
) abi.SampleWindow {
    return .{
        .data = data,
        .len = len,
        .sample_rate_hz = sample_rate_hz,
    };
}

pub fn summarizeWindow(
    window: abi.SampleWindow,
    clip_threshold: f32,
) abi.StatsSummary {
    if (window.len == 0) {
        return .{
            .count = 0,
            .min = 0,
            .max = 0,
            .mean = 0,
            .rms = 0,
            .trend = .flat,
            .clipped = false,
        };
    }

    const samples = window.data[0..window.len];

    var min_value = samples[0];
    var max_value = samples[0];
    var sum: f32 = 0;
    var energy: f32 = 0;
    var clipped = false;
    var direction_changes: u32 = 0;
    var previous_direction: i8 = 0;

    for (samples, 0..) |sample, index| {
        min_value = @min(min_value, sample);
        max_value = @max(max_value, sample);
        sum += sample;
        energy += sample * sample;
        clipped = clipped or @abs(sample) >= clip_threshold;

        if (index == 0) {
            continue;
        }

        const delta = sample - samples[index - 1];
        const direction: i8 = if (delta > 0.0001)
            1
        else if (delta < -0.0001)
            -1
        else
            0;

        if (direction != 0) {
            if (previous_direction != 0 and direction != previous_direction) {
                direction_changes += 1;
            }
            previous_direction = direction;
        }
    }

    const len_f32 = @as(f32, @floatFromInt(window.len));
    const mean = sum / len_f32;
    const rms = @sqrt(energy / len_f32);
    const overall_delta = samples[samples.len - 1] - samples[0];
    const trend: abi.Trend = if (direction_changes >= 2)
        .volatile_signal
    else if (@abs(overall_delta) <= 0.0001)
        .flat
    else if (overall_delta > 0)
        .rising
    else
        .falling;

    return .{
        .count = @intCast(window.len),
        .min = min_value,
        .max = max_value,
        .mean = mean,
        .rms = rms,
        .trend = trend,
        .clipped = clipped,
    };
}

pub fn peakIndex(data: [*]const f32, len: usize) usize {
    if (len == 0) {
        return 0;
    }

    const samples = data[0..len];
    var best_index: usize = 0;
    var best_magnitude = @abs(samples[0]);

    for (samples[1..], 1..) |sample, index| {
        const magnitude = @abs(sample);
        if (magnitude > best_magnitude) {
            best_magnitude = magnitude;
            best_index = index;
        }
    }

    return best_index;
}

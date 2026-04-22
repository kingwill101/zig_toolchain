const bytes = @import("bytes.zig");
const colors = @import("colors.zig");
const metrics = @import("metrics.zig");

pub const abi = struct {
    /// Engine operating modes shared across the ABI.
    pub const Mode = enum(c_int) {
        /// Lowest-latency execution mode.
        fast = 1,
        /// Middle-ground execution mode.
        balanced = 2,
        /// Most defensive execution mode.
        safe = 3,
    };

    /// RGB color tags used by the example pixel data.
    pub const Color = enum(c_int) {
        /// Red channel selected.
        red = 1,
        /// Green channel selected.
        green = 2,
        /// Blue channel selected.
        blue = 3,
    };

    /// Screen-space pixel data with a typed color tag.
    pub const Pixel = extern struct {
        /// Horizontal pixel coordinate.
        x: i32,
        /// Vertical pixel coordinate.
        y: i32,
        /// Display color for this pixel.
        color: Color,
    };

    /// Borrowed pointer-length view over raw bytes.
    pub const ByteView = extern struct {
        /// Pointer to the first byte in the view.
        data: [*]const u8,
        /// Number of bytes available at `data`.
        len: usize,
        /// Whether every byte is ASCII.
        ascii: bool,
    };

    /// Snapshot of the engine state returned to Dart.
    pub const EngineStats = extern struct {
        /// Mode active during the snapshot.
        mode: Mode,
        /// Tick counter captured with the snapshot.
        ticks: u64,
        /// Whether the previous operation succeeded.
        ok: bool,
        /// Last observed payload length.
        last_len: usize,
    };
};

fn modeFromInt(value: c_int) abi.Mode {
    return @enumFromInt(value);
}

fn colorFromInt(value: c_int) abi.Color {
    return @enumFromInt(value);
}

pub fn nextMode(mode: abi.Mode) abi.Mode {
    return modeFromInt(metrics.nextMode(@intFromEnum(mode)));
}

pub fn makePixel(x: i32, y: i32, color: abi.Color) abi.Pixel {
    return .{
        .x = x,
        .y = y,
        .color = color,
    };
}

pub fn shiftPixel(pixel: abi.Pixel, dx: i32, dy: i32) abi.Pixel {
    return .{
        .x = pixel.x + dx,
        .y = pixel.y + dy,
        .color = pixel.color,
    };
}

pub fn cyclePixelColor(pixel: abi.Pixel) abi.Pixel {
    return .{
        .x = pixel.x,
        .y = pixel.y,
        .color = colorFromInt(colors.nextColor(@intFromEnum(pixel.color))),
    };
}

pub fn viewBytes(data: [*]const u8, len: usize) abi.ByteView {
    return .{
        .data = data,
        .len = len,
        .ascii = bytes.isAscii(data, len),
    };
}

pub fn captureStats(
    ticks: u64,
    ok: bool,
    mode: abi.Mode,
    view: abi.ByteView,
) abi.EngineStats {
    return .{
        .mode = mode,
        .ticks = ticks,
        .ok = ok,
        .last_len = view.len,
    };
}

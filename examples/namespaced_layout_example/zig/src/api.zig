const bytes = @import("bytes.zig");
const colors = @import("colors.zig");
const metrics = @import("metrics.zig");

pub const abi = struct {
    pub const Mode = enum(c_int) {
        fast = 1,
        balanced = 2,
        safe = 3,
    };

    pub const Color = enum(c_int) {
        red = 1,
        green = 2,
        blue = 3,
    };

    pub const Pixel = extern struct {
        x: i32,
        y: i32,
        color: Color,
    };

    pub const ByteView = extern struct {
        data: [*]const u8,
        len: usize,
        ascii: bool,
    };

    pub const EngineStats = extern struct {
        mode: Mode,
        ticks: u64,
        ok: bool,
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

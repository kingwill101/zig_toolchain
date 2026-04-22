const api = @import("api.zig");

export var active_mode: api.abi.Mode = .balanced;

export fn current_mode() api.abi.Mode {
    return active_mode;
}

export fn next_mode(mode: api.abi.Mode) api.abi.Mode {
    return api.nextMode(mode);
}

export fn make_pixel(x: i32, y: i32, color: api.abi.Color) api.abi.Pixel {
    return api.makePixel(x, y, color);
}

export fn shift_pixel(pixel: api.abi.Pixel, dx: i32, dy: i32) api.abi.Pixel {
    return api.shiftPixel(pixel, dx, dy);
}

export fn cycle_pixel_color(pixel: api.abi.Pixel) api.abi.Pixel {
    return api.cyclePixelColor(pixel);
}

export fn view_bytes(data: [*]const u8, len: usize) api.abi.ByteView {
    return api.viewBytes(data, len);
}

export fn capture_stats(
    ticks: u64,
    ok: bool,
    mode: api.abi.Mode,
    view: api.abi.ByteView,
) api.abi.EngineStats {
    return api.captureStats(ticks, ok, mode, view);
}

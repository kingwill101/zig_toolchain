//! Namespaced layout example ABI surface.
//! Root exports forward to declarations imported from helper modules.

const api = @import("api.zig");

/// Mutable engine mode exposed as a typed global.
export var active_mode: api.abi.Mode = .balanced;

/// Reads the currently active mode.
export fn current_mode() api.abi.Mode {
    return active_mode;
}

/// Advances to the next mode in the cycle.
export fn next_mode(
    /// Mode to advance from.
    mode: api.abi.Mode,
) api.abi.Mode {
    return api.nextMode(mode);
}

/// Builds a pixel value from coordinates and a color tag.
export fn make_pixel(
    /// Horizontal coordinate to store in the pixel.
    x: i32,
    /// Vertical coordinate to store in the pixel.
    y: i32,
    /// Color to assign to the pixel.
    color: api.abi.Color,
) api.abi.Pixel {
    return api.makePixel(x, y, color);
}

/// Offsets a pixel without changing its color.
export fn shift_pixel(
    /// Pixel to offset.
    pixel: api.abi.Pixel,
    /// Horizontal delta to add.
    dx: i32,
    /// Vertical delta to add.
    dy: i32,
) api.abi.Pixel {
    return api.shiftPixel(pixel, dx, dy);
}

/// Rotates a pixel to the next color.
export fn cycle_pixel_color(pixel: api.abi.Pixel) api.abi.Pixel {
    return api.cyclePixelColor(pixel);
}

/// Creates a pointer-length byte view with ASCII metadata.
export fn view_bytes(
    /// Pointer to the first byte in the source data.
    data: [*]const u8,
    /// Number of bytes to include in the view.
    len: usize,
) api.abi.ByteView {
    return api.viewBytes(data, len);
}

/// Captures the current engine stats snapshot.
export fn capture_stats(
    /// Tick counter to record in the snapshot.
    ticks: u64,
    /// Whether the latest operation succeeded.
    ok: bool,
    /// Mode active while capturing stats.
    mode: api.abi.Mode,
    /// Borrowed payload view to summarize.
    view: api.abi.ByteView,
) api.abi.EngineStats {
    return api.captureStats(ticks, ok, mode, view);
}

pub const ProbeStatus = enum(c_int) {
    ok = 0,
    need_more_data = 1,
    unsupported_format = 2,
    malformed_header = 3,
};

pub const ImageFormat = enum(c_int) {
    unknown = 0,
    png = 1,
    jpeg = 2,
    gif = 3,
    webp = 4,
};

pub const ProbeResult = extern struct {
    format: ImageFormat,
    status: ProbeStatus,
    width: u32,
    height: u32,
    bits_per_channel: u8,
    frame_count_hint: u16,
    has_alpha: bool,
    is_animated: bool,
    header_bytes_consumed: usize,
};

pub fn pendingResult(
    format: ImageFormat,
    consumed: usize,
) ProbeResult {
    return .{
        .format = format,
        .status = .need_more_data,
        .width = 0,
        .height = 0,
        .bits_per_channel = 0,
        .frame_count_hint = 0,
        .has_alpha = false,
        .is_animated = false,
        .header_bytes_consumed = consumed,
    };
}

pub fn unsupportedResult(consumed: usize) ProbeResult {
    return .{
        .format = .unknown,
        .status = .unsupported_format,
        .width = 0,
        .height = 0,
        .bits_per_channel = 0,
        .frame_count_hint = 0,
        .has_alpha = false,
        .is_animated = false,
        .header_bytes_consumed = consumed,
    };
}

pub fn malformedResult(
    format: ImageFormat,
    consumed: usize,
) ProbeResult {
    return .{
        .format = format,
        .status = .malformed_header,
        .width = 0,
        .height = 0,
        .bits_per_channel = 0,
        .frame_count_hint = 0,
        .has_alpha = false,
        .is_animated = false,
        .header_bytes_consumed = consumed,
    };
}

pub fn successResult(
    format: ImageFormat,
    width: u32,
    height: u32,
    bits_per_channel: u8,
    has_alpha: bool,
    is_animated: bool,
    frame_count_hint: u16,
    consumed: usize,
) ProbeResult {
    return .{
        .format = format,
        .status = .ok,
        .width = width,
        .height = height,
        .bits_per_channel = bits_per_channel,
        .frame_count_hint = frame_count_hint,
        .has_alpha = has_alpha,
        .is_animated = is_animated,
        .header_bytes_consumed = consumed,
    };
}

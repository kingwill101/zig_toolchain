const std = @import("std");
const testing = std.testing;

const abi = @import("abi.zig");
const root = @import("root.zig");

test "probe_image parses PNG metadata and acTL animation hints" {
    const png = [_]u8{
        0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
        0x00, 0x00, 0x00, 0x0d, 'I',  'H',  'D',  'R',
        0x00, 0x00, 0x03, 0x20, 0x00, 0x00, 0x02, 0x58,
        0x08, 0x06, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
        0x00, 0x00, 0x00, 0x00, 0x08, 'a',  'c',  'T',
        'L',  0x00, 0x00, 0x00, 0x04, 0x00, 0x00, 0x00,
        0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
        0x00, 'I',  'E',  'N',  'D',  0x00, 0x00, 0x00,
        0x00,
    };

    const result = root.probe_image(png[0..].ptr, png.len);
    try testing.expectEqual(abi.ProbeStatus.ok, result.status);
    try testing.expectEqual(abi.ImageFormat.png, result.format);
    try testing.expectEqual(@as(u32, 800), result.width);
    try testing.expectEqual(@as(u32, 600), result.height);
    try testing.expectEqual(@as(u8, 8), result.bits_per_channel);
    try testing.expect(result.has_alpha);
    try testing.expect(result.is_animated);
    try testing.expectEqual(@as(u16, 4), result.frame_count_hint);
}

test "probe_image parses JPEG dimensions" {
    const jpeg = [_]u8{
        0xff, 0xd8,
        0xff, 0xe0,
        0x00, 0x10,
        0x4a, 0x46,
        0x49, 0x46,
        0x00, 0x01,
        0x02, 0x00,
        0x00, 0x01,
        0x00, 0x01,
        0x00, 0x00,
        0xff, 0xc0,
        0x00, 0x11,
        0x08, 0x00,
        0xc8, 0x01,
        0x40, 0x03,
        0x01, 0x11,
        0x00, 0x02,
        0x11, 0x00,
        0x03, 0x11,
        0x00, 0xff,
        0xd9,
    };

    const result = root.probe_image(jpeg[0..].ptr, jpeg.len);
    try testing.expectEqual(abi.ProbeStatus.ok, result.status);
    try testing.expectEqual(abi.ImageFormat.jpeg, result.format);
    try testing.expectEqual(@as(u32, 320), result.width);
    try testing.expectEqual(@as(u32, 200), result.height);
    try testing.expectEqual(@as(u8, 8), result.bits_per_channel);
    try testing.expect(!result.has_alpha);
    try testing.expect(!result.is_animated);
}

test "probe_image parses GIF animation and transparency hints" {
    const gif = [_]u8{
        'G',  'I',  'F',  '8',  '9',  'a',  0x02, 0x00,
        0x01, 0x00, 0x00, 0x00, 0x00, 0x21, 0xf9, 0x04,
        0x01, 0x00, 0x00, 0x00, 0x00, 0x2c, 0x00, 0x00,
        0x00, 0x00, 0x02, 0x00, 0x01, 0x00, 0x00, 0x02,
        0x02, 0x4c, 0x01, 0x00, 0x21, 0xf9, 0x04, 0x01,
        0x00, 0x00, 0x00, 0x00, 0x2c, 0x00, 0x00, 0x00,
        0x00, 0x02, 0x00, 0x01, 0x00, 0x00, 0x02, 0x02,
        0x4c, 0x01, 0x00, 0x3b,
    };

    const result = root.probe_image(gif[0..].ptr, gif.len);
    try testing.expectEqual(abi.ProbeStatus.ok, result.status);
    try testing.expectEqual(abi.ImageFormat.gif, result.format);
    try testing.expectEqual(@as(u32, 2), result.width);
    try testing.expectEqual(@as(u32, 1), result.height);
    try testing.expect(result.has_alpha);
    try testing.expect(result.is_animated);
    try testing.expectEqual(@as(u16, 2), result.frame_count_hint);
}

test "probe_image parses WebP VP8X canvas metadata" {
    const webp = [_]u8{
        'R',  'I',  'F',  'F',  0x16, 0x00, 0x00, 0x00,
        'W',  'E',  'B',  'P',  'V',  'P',  '8',  'X',
        0x0a, 0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00,
        0x7f, 0x02, 0x00, 0x67, 0x01, 0x00,
    };

    const result = root.probe_image(webp[0..].ptr, webp.len);
    try testing.expectEqual(abi.ProbeStatus.ok, result.status);
    try testing.expectEqual(abi.ImageFormat.webp, result.format);
    try testing.expectEqual(@as(u32, 640), result.width);
    try testing.expectEqual(@as(u32, 360), result.height);
    try testing.expect(result.has_alpha);
    try testing.expect(!result.is_animated);
}

test "probe_image reports need_more_data for truncated known headers" {
    const truncated_png = [_]u8{
        0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
        0x00, 0x00, 0x00, 0x0d, 'I',  'H',  'D',  'R',
        0x00, 0x00, 0x00, 0x10,
    };

    const result = root.probe_image(
        truncated_png[0..].ptr,
        truncated_png.len,
    );
    try testing.expectEqual(abi.ProbeStatus.need_more_data, result.status);
    try testing.expectEqual(abi.ImageFormat.png, result.format);
}

test "probe_image reports unsupported_format for unrelated bytes" {
    const unknown = [_]u8{ 'n', 'o', 't', ' ', 'i', 'm', 'a', 'g', 'e', '!', '!', '!' };

    const result = root.probe_image(unknown[0..].ptr, unknown.len);
    try testing.expectEqual(abi.ProbeStatus.unsupported_format, result.status);
    try testing.expectEqual(abi.ImageFormat.unknown, result.format);
}

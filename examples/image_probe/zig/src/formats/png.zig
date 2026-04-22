const std = @import("std");

const abi = @import("../abi.zig");
const bytes = @import("../bytes.zig");

pub const signature = [_]u8{ 0x89, 'P', 'N', 'G', 0x0d, 0x0a, 0x1a, 0x0a };

pub fn probe(input: []const u8) abi.ProbeResult {
    if (input.len < 33) {
        return abi.pendingResult(.png, input.len);
    }

    if (!bytes.hasPrefix(input, signature[0..])) {
        return abi.unsupportedResult(input.len);
    }

    const ihdr_length = bytes.readU32Be(input, 8);
    if (ihdr_length != 13) {
        return abi.malformedResult(.png, 12);
    }
    if (!std.mem.eql(u8, input[12..16], "IHDR")) {
        return abi.malformedResult(.png, 16);
    }

    const width = bytes.readU32Be(input, 16);
    const height = bytes.readU32Be(input, 20);
    if (width == 0 or height == 0) {
        return abi.malformedResult(.png, 24);
    }

    const bit_depth = input[24];
    const color_type = input[25];
    const has_alpha = color_type == 4 or color_type == 6;
    var is_animated = false;
    var frame_count: u16 = 1;
    var consumed: usize = 33;

    var offset: usize = 8;
    while (offset + 12 <= input.len) {
        const chunk_length = bytes.readU32Be(input, offset);
        const chunk_total = @as(usize, chunk_length) + 12;
        if (offset + chunk_total > input.len) {
            break;
        }

        const chunk_type = input[offset + 4 .. offset + 8];
        consumed = offset + chunk_total;

        if (std.mem.eql(u8, chunk_type, "acTL") and chunk_length >= 8) {
            is_animated = true;
            const advertised_frames = bytes.readU32Be(input, offset + 8);
            frame_count = if (advertised_frames == 0)
                1
            else
                bytes.clampFrameCount(advertised_frames);
        }

        if (std.mem.eql(u8, chunk_type, "IDAT") or
            std.mem.eql(u8, chunk_type, "IEND"))
        {
            break;
        }

        offset += chunk_total;
    }

    return abi.successResult(
        .png,
        width,
        height,
        bit_depth,
        has_alpha,
        is_animated,
        frame_count,
        consumed,
    );
}

const std = @import("std");

const abi = @import("../abi.zig");
const bytes = @import("../bytes.zig");

pub fn looksLikeWebp(input: []const u8) bool {
    return input.len >= 12 and
        std.mem.eql(u8, input[0..4], "RIFF") and
        std.mem.eql(u8, input[8..12], "WEBP");
}

pub fn probe(input: []const u8) abi.ProbeResult {
    if (input.len < 20) {
        return abi.pendingResult(.webp, input.len);
    }

    if (!looksLikeWebp(input)) {
        return abi.unsupportedResult(input.len);
    }

    var width: u32 = 0;
    var height: u32 = 0;
    var bits_per_channel: u8 = 8;
    var has_alpha = false;
    var is_animated = false;
    var frame_count: u16 = 0;
    var consumed: usize = 12;
    var have_dimensions = false;
    var truncated = false;

    var offset: usize = 12;
    while (offset + 8 <= input.len) {
        const chunk_size = bytes.readU32Le(input, offset + 4);
        const payload_start = offset + 8;
        const payload_end = payload_start + @as(usize, chunk_size);
        if (payload_end > input.len) {
            truncated = true;
            break;
        }

        const fourcc = input[offset .. offset + 4];
        consumed = payload_end;

        if (std.mem.eql(u8, fourcc, "VP8X")) {
            if (chunk_size < 10) {
                return abi.malformedResult(.webp, payload_end);
            }

            const flags = input[payload_start];
            has_alpha = has_alpha or ((flags & 0x10) != 0);
            is_animated = is_animated or ((flags & 0x02) != 0);
            width = bytes.readU24Le(input, payload_start + 4) + 1;
            height = bytes.readU24Le(input, payload_start + 7) + 1;
            have_dimensions = true;
        } else if (std.mem.eql(u8, fourcc, "VP8L")) {
            if (chunk_size < 5 or input[payload_start] != 0x2F) {
                return abi.malformedResult(.webp, payload_end);
            }

            const packed_header = bytes.readU32Le(input, payload_start + 1);
            width = (packed_header & 0x3FFF) + 1;
            height = ((packed_header >> 14) & 0x3FFF) + 1;
            has_alpha = has_alpha or (((packed_header >> 28) & 0x01) != 0);
            bits_per_channel = 8;
            have_dimensions = true;
        } else if (std.mem.eql(u8, fourcc, "VP8 ")) {
            if (chunk_size < 10) {
                return abi.malformedResult(.webp, payload_end);
            }
            if (input[payload_start + 3] != 0x9D or
                input[payload_start + 4] != 0x01 or
                input[payload_start + 5] != 0x2A)
            {
                return abi.malformedResult(.webp, payload_end);
            }

            const raw_width = bytes.readU16Le(input, payload_start + 6);
            const raw_height = bytes.readU16Le(input, payload_start + 8);
            width = raw_width & 0x3FFF;
            height = raw_height & 0x3FFF;
            bits_per_channel = 8;
            have_dimensions = true;
        } else if (std.mem.eql(u8, fourcc, "ALPH")) {
            has_alpha = true;
        } else if (std.mem.eql(u8, fourcc, "ANIM")) {
            is_animated = true;
        } else if (std.mem.eql(u8, fourcc, "ANMF")) {
            is_animated = true;
            if (frame_count < std.math.maxInt(u16)) {
                frame_count += 1;
            }
        }

        offset = payload_end + @as(usize, chunk_size & 1);
    }

    if (!have_dimensions) {
        return if (truncated)
            abi.pendingResult(.webp, input.len)
        else
            abi.malformedResult(.webp, consumed);
    }

    if (width == 0 or height == 0) {
        return abi.malformedResult(.webp, consumed);
    }

    if (!is_animated and frame_count == 0) {
        frame_count = 1;
    }

    return abi.successResult(
        .webp,
        width,
        height,
        bits_per_channel,
        has_alpha,
        is_animated,
        frame_count,
        consumed,
    );
}

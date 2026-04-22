const std = @import("std");

const abi = @import("../abi.zig");
const bytes = @import("../bytes.zig");

pub fn looksLikeGif(input: []const u8) bool {
    return bytes.hasPrefix(input, "GIF87a") or bytes.hasPrefix(input, "GIF89a");
}

pub fn probe(input: []const u8) abi.ProbeResult {
    if (input.len < 13) {
        return abi.pendingResult(.gif, input.len);
    }

    if (!looksLikeGif(input)) {
        return abi.unsupportedResult(input.len);
    }

    const width = bytes.readU16Le(input, 6);
    const height = bytes.readU16Le(input, 8);
    if (width == 0 or height == 0) {
        return abi.malformedResult(.gif, 10);
    }

    const packed_fields = input[10];
    const bits_per_channel = ((packed_fields >> 4) & 0x07) + 1;

    var has_alpha = false;
    var frame_count: u16 = 0;
    var consumed: usize = 13;
    var offset: usize = 13;

    const global_color_table_size = bytes.gifColorTableSizeBytes(packed_fields);
    if (offset + global_color_table_size > input.len) {
        return abi.successResult(
            .gif,
            width,
            height,
            bits_per_channel,
            false,
            false,
            1,
            input.len,
        );
    }

    offset += global_color_table_size;
    consumed = offset;

    while (offset < input.len) {
        switch (input[offset]) {
            0x21 => {
                if (offset + 2 >= input.len) {
                    break;
                }

                const extension_label = input[offset + 1];
                if (extension_label == 0xF9) {
                    if (offset + 8 > input.len) {
                        break;
                    }

                    const block_size = input[offset + 2];
                    if (block_size < 4) {
                        return abi.malformedResult(.gif, offset + 3);
                    }

                    has_alpha = has_alpha or ((input[offset + 3] & 0x01) != 0);
                    const next = bytes.skipGifSubBlocks(
                        input,
                        offset + 3 + block_size,
                    ) orelse break;
                    consumed = next;
                    offset = next;
                    continue;
                }

                const next = bytes.skipGifSubBlocks(input, offset + 2) orelse break;
                consumed = next;
                offset = next;
            },
            0x2C => {
                if (offset + 10 > input.len) {
                    break;
                }

                const descriptor_packed = input[offset + 9];
                offset += 10;
                const local_color_table_size = bytes.gifColorTableSizeBytes(
                    descriptor_packed,
                );
                if (offset + local_color_table_size > input.len) {
                    break;
                }

                offset += local_color_table_size;
                if (offset >= input.len) {
                    break;
                }

                offset += 1;
                const next = bytes.skipGifSubBlocks(input, offset) orelse break;
                offset = next;
                consumed = next;
                if (frame_count < std.math.maxInt(u16)) {
                    frame_count += 1;
                }
            },
            0x3B => {
                consumed = offset + 1;
                break;
            },
            else => return abi.malformedResult(.gif, offset),
        }
    }

    if (frame_count == 0) {
        frame_count = 1;
    }

    return abi.successResult(
        .gif,
        width,
        height,
        bits_per_channel,
        has_alpha,
        frame_count > 1,
        frame_count,
        consumed,
    );
}

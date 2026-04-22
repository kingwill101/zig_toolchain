const std = @import("std");

pub fn hasPrefix(input: []const u8, prefix: []const u8) bool {
    return input.len >= prefix.len and std.mem.eql(u8, input[0..prefix.len], prefix);
}

pub fn readU16Le(input: []const u8, offset: usize) u16 {
    return (@as(u16, input[offset + 1]) << 8) | input[offset];
}

pub fn readU16Be(input: []const u8, offset: usize) u16 {
    return (@as(u16, input[offset]) << 8) | input[offset + 1];
}

pub fn readU24Le(input: []const u8, offset: usize) u32 {
    return (@as(u32, input[offset + 2]) << 16) |
        (@as(u32, input[offset + 1]) << 8) |
        input[offset];
}

pub fn readU32Le(input: []const u8, offset: usize) u32 {
    return (@as(u32, input[offset + 3]) << 24) |
        (@as(u32, input[offset + 2]) << 16) |
        (@as(u32, input[offset + 1]) << 8) |
        input[offset];
}

pub fn readU32Be(input: []const u8, offset: usize) u32 {
    return (@as(u32, input[offset]) << 24) |
        (@as(u32, input[offset + 1]) << 16) |
        (@as(u32, input[offset + 2]) << 8) |
        input[offset + 3];
}

pub fn clampFrameCount(value: u32) u16 {
    return if (value > std.math.maxInt(u16))
        std.math.maxInt(u16)
    else
        @intCast(value);
}

pub fn gifColorTableSizeBytes(packed_fields: u8) usize {
    if ((packed_fields & 0x80) == 0) {
        return 0;
    }

    return 3 * (@as(usize, 1) << @intCast((packed_fields & 0x07) + 1));
}

pub fn skipGifSubBlocks(input: []const u8, start: usize) ?usize {
    var offset = start;
    while (true) {
        if (offset >= input.len) {
            return null;
        }

        const block_size = input[offset];
        offset += 1;
        if (block_size == 0) {
            return offset;
        }

        if (offset + block_size > input.len) {
            return null;
        }
        offset += block_size;
    }
}

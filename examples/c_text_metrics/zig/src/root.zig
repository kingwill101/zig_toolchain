const std = @import("std");
const abi = @import("abi.zig");

extern fn text_scan_buffer(
    data: [*]const u8,
    len: usize,
    options: *const abi.TextScanOptions,
    out_result: *abi.TextScanResult,
) void;

extern fn text_find_substring(
    haystack: [*]const u8,
    haystack_len: usize,
    needle: [*]const u8,
    needle_len: usize,
    case_sensitive: bool,
) i64;

/// Scans UTF-8 bytes with package-owned C code compiled by Zig.
pub export fn scan_text(
    /// Pointer to the first readable byte in the text buffer.
    data: [*]const u8,
    /// Number of readable bytes at `data`.
    len: usize,
    /// Tokenization options forwarded to the C scanner.
    options: abi.TextScanOptions,
) abi.TextScanResult {
    var result: abi.TextScanResult = undefined;
    text_scan_buffer(data, len, &options, &result);
    return result;
}

/// Finds the first occurrence of `needle` in `haystack`.
pub export fn find_substring(
    /// Pointer to the haystack bytes.
    haystack: [*]const u8,
    /// Number of readable bytes at `haystack`.
    haystack_len: usize,
    /// Pointer to the needle bytes.
    needle: [*]const u8,
    /// Number of readable bytes at `needle`.
    needle_len: usize,
    /// Whether to compare bytes case-sensitively.
    case_sensitive: bool,
) i64 {
    return text_find_substring(
        haystack,
        haystack_len,
        needle,
        needle_len,
        case_sensitive,
    );
}

test "scan_text aggregates metrics from package-owned C code" {
    const sample = "alpha_beta gamma-42\nthird line 99";
    const result = scan_text(sample.ptr, sample.len, .{
        .treat_underscore_as_word = true,
        .treat_hyphen_as_word = true,
    });

    try std.testing.expectEqual(@as(u64, 33), result.byte_length);
    try std.testing.expectEqual(@as(u64, 2), result.line_count);
    try std.testing.expectEqual(@as(u64, 5), result.word_count);
    try std.testing.expectEqual(@as(u64, 4), result.whitespace_count);
    try std.testing.expectEqual(@as(u64, 4), result.digit_count);
    try std.testing.expectEqual(@as(u64, 19), result.longest_line_bytes);
    try std.testing.expectEqual(@as(i64, -1), result.first_non_ascii_offset);
    try std.testing.expectEqual(abi.TextLineEnding.lf, result.line_ending);
    try std.testing.expect(result.ascii_only);
    try std.testing.expect(!result.ends_with_newline);
    try std.testing.expect(!result.has_trailing_whitespace);
}

test "scan_text finds the first non-ASCII byte offset" {
    const sample = "snowman ☃";
    const result = scan_text(sample.ptr, sample.len, .{
        .treat_underscore_as_word = false,
        .treat_hyphen_as_word = false,
    });

    try std.testing.expectEqual(@as(i64, 8), result.first_non_ascii_offset);
    try std.testing.expect(!result.ascii_only);
}

test "find_substring supports case-sensitive and case-insensitive search" {
    const sample = "alpha_beta gamma-42\nthird line 99";

    try std.testing.expectEqual(
        @as(i64, 11),
        find_substring(sample.ptr, sample.len, "gamma".ptr, "gamma".len, true),
    );
    try std.testing.expectEqual(
        @as(i64, -1),
        find_substring(sample.ptr, sample.len, "GAMMA".ptr, "GAMMA".len, true),
    );
    try std.testing.expectEqual(
        @as(i64, 11),
        find_substring(sample.ptr, sample.len, "GAMMA".ptr, "GAMMA".len, false),
    );
}

/// Kind of line endings observed while scanning a buffer.
pub const TextLineEnding = enum(c_int) {
    /// The buffer did not contain any line-ending bytes.
    none = 0,
    /// The buffer only used `\n`.
    lf = 1,
    /// The buffer only used `\r\n`.
    crlf = 2,
    /// The buffer only used `\r`.
    cr = 3,
    /// The buffer mixed multiple line-ending styles.
    mixed = 4,
};

/// Word-detection toggles forwarded to the C scanner.
pub const TextScanOptions = extern struct {
    /// Whether `_` should remain inside a word token.
    treat_underscore_as_word: bool,
    /// Whether `-` should remain inside a word token.
    treat_hyphen_as_word: bool,
};

/// Aggregate metadata returned by the C scanner.
pub const TextScanResult = extern struct {
    /// Total UTF-8 byte length that was scanned.
    byte_length: u64,
    /// Logical line count, including a trailing empty line after a newline.
    line_count: u64,
    /// Word count under the active tokenization rules.
    word_count: u64,
    /// Number of ASCII whitespace bytes encountered.
    whitespace_count: u64,
    /// Number of ASCII digit bytes encountered.
    digit_count: u64,
    /// Longest line width in bytes, excluding newline bytes.
    longest_line_bytes: u64,
    /// Offset of the first non-ASCII byte, or `-1` when fully ASCII.
    first_non_ascii_offset: i64,
    /// Line-ending classification observed while scanning.
    line_ending: TextLineEnding,
    /// Whether every byte in the input was ASCII.
    ascii_only: bool,
    /// Whether the buffer ended with `\r` or `\n`.
    ends_with_newline: bool,
    /// Whether the final logical line ends with trailing whitespace.
    has_trailing_whitespace: bool,
};

import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:typed_data';

import 'package:ffi/ffi.dart' as pkg_ffi;

import 'ffi.g.dart' as bindings;

/// Public line-ending classification decoupled from the generated bindings.
enum TextLineEnding { none, lf, crlf, cr, mixed }

/// Options that tweak the package-owned C scanner.
final class TextScanOptions {
  const TextScanOptions({
    this.treatUnderscoreAsWord = false,
    this.treatHyphenAsWord = false,
  });

  final bool treatUnderscoreAsWord;
  final bool treatHyphenAsWord;
}

/// Aggregate metadata returned by the C text scanner.
final class TextScanResult {
  const TextScanResult({
    required this.byteLength,
    required this.lineCount,
    required this.wordCount,
    required this.whitespaceCount,
    required this.digitCount,
    required this.longestLineBytes,
    required this.firstNonAsciiOffset,
    required this.lineEnding,
    required this.asciiOnly,
    required this.endsWithNewline,
    required this.hasTrailingWhitespace,
  });

  factory TextScanResult._fromBindings(bindings.abi_TextScanResult raw) {
    return TextScanResult(
      byteLength: raw.byte_length,
      lineCount: raw.line_count,
      wordCount: raw.word_count,
      whitespaceCount: raw.whitespace_count,
      digitCount: raw.digit_count,
      longestLineBytes: raw.longest_line_bytes,
      firstNonAsciiOffset: raw.first_non_ascii_offset,
      lineEnding: _lineEndingFromBindings(raw.line_ending),
      asciiOnly: raw.ascii_only,
      endsWithNewline: raw.ends_with_newline,
      hasTrailingWhitespace: raw.has_trailing_whitespace,
    );
  }

  final int byteLength;
  final int lineCount;
  final int wordCount;
  final int whitespaceCount;
  final int digitCount;
  final int longestLineBytes;
  final int firstNonAsciiOffset;
  final TextLineEnding lineEnding;
  final bool asciiOnly;
  final bool endsWithNewline;
  final bool hasTrailingWhitespace;

  bool get hasNonAscii => !asciiOnly;

  @override
  String toString() {
    return 'TextScanResult('
        'byteLength: $byteLength, '
        'lineCount: $lineCount, '
        'wordCount: $wordCount, '
        'whitespaceCount: $whitespaceCount, '
        'digitCount: $digitCount, '
        'longestLineBytes: $longestLineBytes, '
        'firstNonAsciiOffset: $firstNonAsciiOffset, '
        'lineEnding: $lineEnding, '
        'asciiOnly: $asciiOnly, '
        'endsWithNewline: $endsWithNewline, '
        'hasTrailingWhitespace: $hasTrailingWhitespace'
        ')';
  }
}

/// Scans UTF-8 bytes with the package-owned C implementation.
TextScanResult scanUtf8(
  Uint8List bytes, {
  TextScanOptions options = const TextScanOptions(),
}) {
  final dataPointer = pkg_ffi.calloc<ffi.Uint8>(
    bytes.isEmpty ? 1 : bytes.length,
  );
  final optionsPointer = pkg_ffi.calloc<bindings.abi_TextScanOptions>();

  try {
    if (bytes.isNotEmpty) {
      dataPointer.asTypedList(bytes.length).setAll(0, bytes);
    }

    optionsPointer.ref
      ..treat_underscore_as_word = options.treatUnderscoreAsWord
      ..treat_hyphen_as_word = options.treatHyphenAsWord;

    final raw = bindings.scan_text(
      dataPointer,
      bytes.length,
      optionsPointer.ref,
    );
    return TextScanResult._fromBindings(raw);
  } finally {
    pkg_ffi.calloc
      ..free(optionsPointer)
      ..free(dataPointer);
  }
}

/// Encodes [text] as UTF-8 and scans it with the C implementation.
TextScanResult scanText(
  String text, {
  TextScanOptions options = const TextScanOptions(),
}) {
  return scanUtf8(Uint8List.fromList(utf8.encode(text)), options: options);
}

/// Searches [needle] inside [haystack] using the C implementation.
int findUtf8Substring(
  Uint8List haystack,
  Uint8List needle, {
  bool caseSensitive = true,
}) {
  final haystackPointer = pkg_ffi.calloc<ffi.Uint8>(
    haystack.isEmpty ? 1 : haystack.length,
  );
  final needlePointer = pkg_ffi.calloc<ffi.Uint8>(
    needle.isEmpty ? 1 : needle.length,
  );

  try {
    if (haystack.isNotEmpty) {
      haystackPointer.asTypedList(haystack.length).setAll(0, haystack);
    }
    if (needle.isNotEmpty) {
      needlePointer.asTypedList(needle.length).setAll(0, needle);
    }

    return bindings.find_substring(
      haystackPointer,
      haystack.length,
      needlePointer,
      needle.length,
      caseSensitive,
    );
  } finally {
    pkg_ffi.calloc
      ..free(needlePointer)
      ..free(haystackPointer);
  }
}

/// Encodes [haystack] and [needle] as UTF-8 before searching.
int findSubstring(String haystack, String needle, {bool caseSensitive = true}) {
  return findUtf8Substring(
    Uint8List.fromList(utf8.encode(haystack)),
    Uint8List.fromList(utf8.encode(needle)),
    caseSensitive: caseSensitive,
  );
}

TextLineEnding _lineEndingFromBindings(bindings.abi_TextLineEnding value) {
  return switch (value) {
    bindings.abi_TextLineEnding.none => TextLineEnding.none,
    bindings.abi_TextLineEnding.lf => TextLineEnding.lf,
    bindings.abi_TextLineEnding.crlf => TextLineEnding.crlf,
    bindings.abi_TextLineEnding.cr => TextLineEnding.cr,
    bindings.abi_TextLineEnding.mixed => TextLineEnding.mixed,
  };
}

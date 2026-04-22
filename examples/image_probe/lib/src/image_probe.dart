import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart' as pkg_ffi;

import 'ffi.g.dart' as bindings;

/// Cheap image-header metadata extracted without fully decoding the file.
final class ImageProbeResult {
  const ImageProbeResult({
    required this.format,
    required this.status,
    required this.width,
    required this.height,
    required this.bitsPerChannel,
    required this.hasAlpha,
    required this.isAnimated,
    required this.frameCountHint,
    required this.headerBytesConsumed,
  });

  factory ImageProbeResult._fromBindings(bindings.abi_ProbeResult raw) {
    return ImageProbeResult(
      format: _formatFromBindings(raw.format),
      status: _statusFromBindings(raw.status),
      width: raw.width,
      height: raw.height,
      bitsPerChannel: raw.bits_per_channel,
      hasAlpha: raw.has_alpha,
      isAnimated: raw.is_animated,
      frameCountHint: raw.frame_count_hint,
      headerBytesConsumed: raw.header_bytes_consumed,
    );
  }

  /// Detected image container.
  final ImageFormat format;

  /// Probe outcome.
  final ProbeStatus status;

  /// Parsed width in pixels when available.
  final int width;

  /// Parsed height in pixels when available.
  final int height;

  /// Best-effort per-channel precision from the file header.
  final int bitsPerChannel;

  /// Whether the image advertises transparency.
  final bool hasAlpha;

  /// Whether the image advertises animation or multiple frames.
  final bool isAnimated;

  /// Number of frames observed or advertised in the scanned header region.
  final int frameCountHint;

  /// Number of source bytes the Zig probe consumed while parsing.
  final int headerBytesConsumed;

  /// Whether the probe produced usable metadata.
  bool get isSuccess => status == ProbeStatus.ok;

  /// Pixel count derived from the probed dimensions.
  int get pixelCount => width * height;

  @override
  String toString() {
    return 'ImageProbeResult('
        'format: $format, '
        'status: $status, '
        'size: ${width}x$height, '
        'bitsPerChannel: $bitsPerChannel, '
        'hasAlpha: $hasAlpha, '
        'isAnimated: $isAnimated, '
        'frameCountHint: $frameCountHint, '
        'headerBytesConsumed: $headerBytesConsumed'
        ')';
  }
}

/// Public image format enum decoupled from the generated bindings.
enum ImageFormat { unknown, png, jpeg, gif, webp }

/// Public probe status enum decoupled from the generated bindings.
enum ProbeStatus { ok, needMoreData, unsupportedFormat, malformedHeader }

/// Probes image metadata from in-memory bytes.
ImageProbeResult probeImage(Uint8List bytes) {
  final pointer = pkg_ffi.calloc<ffi.Uint8>(bytes.isEmpty ? 1 : bytes.length);
  try {
    if (bytes.isNotEmpty) {
      pointer.asTypedList(bytes.length).setAll(0, bytes);
    }
    final raw = bindings.probe_image(pointer, bytes.length);
    return ImageProbeResult._fromBindings(raw);
  } finally {
    pkg_ffi.calloc.free(pointer);
  }
}

/// Reads a file and probes its image metadata.
Future<ImageProbeResult> probeImageFile(File file) async {
  return probeImage(await file.readAsBytes());
}

ImageFormat _formatFromBindings(bindings.abi_ImageFormat value) {
  return switch (value) {
    bindings.abi_ImageFormat.unknown => ImageFormat.unknown,
    bindings.abi_ImageFormat.png => ImageFormat.png,
    bindings.abi_ImageFormat.jpeg => ImageFormat.jpeg,
    bindings.abi_ImageFormat.gif => ImageFormat.gif,
    bindings.abi_ImageFormat.webp => ImageFormat.webp,
  };
}

ProbeStatus _statusFromBindings(bindings.abi_ProbeStatus value) {
  return switch (value) {
    bindings.abi_ProbeStatus.ok => ProbeStatus.ok,
    bindings.abi_ProbeStatus.need_more_data => ProbeStatus.needMoreData,
    bindings.abi_ProbeStatus.unsupported_format =>
      ProbeStatus.unsupportedFormat,
    bindings.abi_ProbeStatus.malformed_header => ProbeStatus.malformedHeader,
  };
}

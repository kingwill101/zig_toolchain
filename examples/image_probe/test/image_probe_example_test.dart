import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:image_probe_example/image_probe_example.dart';
import 'package:test/test.dart';

void main() {
  test('probeImage extracts metadata from generated PNG images', () {
    final png = _encodeRandomPng(width: 800, height: 600, seed: 11);
    final result = probeImage(png);

    expect(result.status, ProbeStatus.ok);
    expect(result.format, ImageFormat.png);
    expect(result.width, 800);
    expect(result.height, 600);
    expect(result.bitsPerChannel, 8);
    expect(result.hasAlpha, isTrue);
    expect(result.isAnimated, isFalse);
    expect(result.frameCountHint, 1);
  });

  test('probeImage extracts animation hints from generated APNG images', () {
    final png = _encodeRandomApng(width: 96, height: 48, seed: 21);
    final result = probeImage(png);

    expect(result.status, ProbeStatus.ok);
    expect(result.format, ImageFormat.png);
    expect(result.width, 96);
    expect(result.height, 48);
    expect(result.bitsPerChannel, 8);
    expect(result.hasAlpha, isTrue);
    expect(result.isAnimated, isTrue);
    expect(result.frameCountHint, greaterThanOrEqualTo(2));
  });

  test('probeImage extracts metadata from generated JPEG images', () {
    final result = probeImage(
      _encodeRandomJpeg(width: 320, height: 200, seed: 31),
    );

    expect(result.status, ProbeStatus.ok);
    expect(result.format, ImageFormat.jpeg);
    expect(result.width, 320);
    expect(result.height, 200);
    expect(result.bitsPerChannel, 8);
    expect(result.hasAlpha, isFalse);
    expect(result.isAnimated, isFalse);
    expect(result.frameCountHint, 1);
  });

  test('probeImage extracts animation hints from generated GIF images', () {
    final gif = _encodeRandomGif(width: 48, height: 32, seed: 41);
    final result = probeImage(gif);

    expect(result.status, ProbeStatus.ok);
    expect(result.format, ImageFormat.gif);
    expect(result.width, 48);
    expect(result.height, 32);
    expect(result.isAnimated, isTrue);
    expect(result.frameCountHint, greaterThanOrEqualTo(2));
  });

  test('probeImage extracts WebP canvas metadata', () {
    final result = probeImage(
      _webpVp8xBytes(width: 640, height: 360, hasAlpha: true),
    );

    expect(result.status, ProbeStatus.ok);
    expect(result.format, ImageFormat.webp);
    expect(result.width, 640);
    expect(result.height, 360);
    expect(result.bitsPerChannel, 8);
    expect(result.hasAlpha, isTrue);
    expect(result.isAnimated, isFalse);
    expect(result.frameCountHint, 1);
  });

  test('probeImage reports needMoreData for truncated known headers', () {
    final png = _encodeRandomPng(width: 16, height: 16, seed: 51);
    final result = probeImage(Uint8List.sublistView(png, 0, 20));

    expect(result.status, ProbeStatus.needMoreData);
    expect(result.format, ImageFormat.png);
  });

  test('probeImage reports unsupportedFormat for unrelated bytes', () {
    final result = probeImage(Uint8List.fromList('not an image'.codeUnits));

    expect(result.status, ProbeStatus.unsupportedFormat);
    expect(result.format, ImageFormat.unknown);
  });

  test('probeImageFile wraps the bytes API', () async {
    final directory = await Directory.systemTemp.createTemp(
      'image_probe_example_',
    );
    addTearDown(() async {
      if (directory.existsSync()) {
        await directory.delete(recursive: true);
      }
    });

    final file = File('${directory.path}/sample.png');
    await file.writeAsBytes(
      _encodeRandomPng(width: 256, height: 144, seed: 61),
    );

    final result = await probeImageFile(file);
    expect(result.status, ProbeStatus.ok);
    expect(result.format, ImageFormat.png);
    expect(result.width, 256);
    expect(result.height, 144);
    expect(result.hasAlpha, isTrue);
  });
}

Uint8List _encodeRandomPng({
  required int width,
  required int height,
  required int seed,
}) {
  return img.encodePng(_randomImage(width: width, height: height, seed: seed));
}

Uint8List _encodeRandomApng({
  required int width,
  required int height,
  required int seed,
}) {
  final first = _randomImage(width: width, height: height, seed: seed)
    ..frameType = img.FrameType.animation
    ..loopCount = 0
    ..frameDuration = 40;
  final second = _randomImage(width: width, height: height, seed: seed + 1)
    ..frameDuration = 50;
  first.addFrame(second);
  return img.encodePng(first);
}

Uint8List _encodeRandomJpeg({
  required int width,
  required int height,
  required int seed,
}) {
  return img.encodeJpg(
    _randomImage(width: width, height: height, seed: seed, withAlpha: false),
    quality: 92,
  );
}

Uint8List _encodeRandomGif({
  required int width,
  required int height,
  required int seed,
}) {
  final first = _randomImage(width: width, height: height, seed: seed)
    ..frameType = img.FrameType.animation
    ..loopCount = 0
    ..frameDuration = 30;
  final second = _randomImage(width: width, height: height, seed: seed + 1)
    ..frameDuration = 45;
  first.addFrame(second);
  return img.encodeGif(first);
}

img.Image _randomImage({
  required int width,
  required int height,
  required int seed,
  bool withAlpha = true,
}) {
  final random = Random(seed);
  final image = img.Image(
    width: width,
    height: height,
    numChannels: withAlpha ? 4 : 3,
  );

  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final red = (x * 17 + y * 29 + random.nextInt(256)) & 0xff;
      final green = (x * 11 + y * 31 + random.nextInt(256)) & 0xff;
      final blue = (x * 7 + y * 37 + random.nextInt(256)) & 0xff;
      final alpha = withAlpha
          ? ((x + y + seed).isEven ? 255 : 48 + random.nextInt(208))
          : 255;
      image.setPixelRgba(x, y, red, green, blue, alpha);
    }
  }

  return image;
}

Uint8List _webpVp8xBytes({
  required int width,
  required int height,
  bool hasAlpha = false,
  bool animated = false,
}) {
  final flags = (hasAlpha ? 0x10 : 0) | (animated ? 0x02 : 0);
  final chunks = <int>[
    ...'WEBP'.codeUnits,
    ...'VP8X'.codeUnits,
    ..._u32le(10),
    flags,
    0,
    0,
    0,
    ..._u24le(width - 1),
    ..._u24le(height - 1),
  ];

  if (animated) {
    chunks.addAll([
      ...'ANIM'.codeUnits,
      ..._u32le(6),
      0,
      0,
      0,
      0,
      0,
      0,
      ...'ANMF'.codeUnits,
      ..._u32le(16),
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      ...'ANMF'.codeUnits,
      ..._u32le(16),
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
    ]);
  }

  return Uint8List.fromList([
    ...'RIFF'.codeUnits,
    ..._u32le(chunks.length),
    ...chunks,
  ]);
}

List<int> _u24le(int value) => [
  value & 0xff,
  (value >> 8) & 0xff,
  (value >> 16) & 0xff,
];

List<int> _u32le(int value) => [
  value & 0xff,
  (value >> 8) & 0xff,
  (value >> 16) & 0xff,
  (value >> 24) & 0xff,
];

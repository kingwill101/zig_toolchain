import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_probe_example/image_probe_example.dart';

void main() {
  runApp(const FlutterImageProbeApp());
}

final class FlutterImageProbeApp extends StatelessWidget {
  const FlutterImageProbeApp({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0F766E),
      brightness: Brightness.light,
    );

    return MaterialApp(
      title: 'Flutter Image Probe',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: colorScheme,
        scaffoldBackgroundColor: const Color(0xFFF4F7F2),
      ),
      home: const ProbeHomePage(),
    );
  }
}

final class ProbeHomePage extends StatefulWidget {
  const ProbeHomePage({super.key});

  @override
  State<ProbeHomePage> createState() => _ProbeHomePageState();
}

final class _ProbeHomePageState extends State<ProbeHomePage> {
  bool _isRunning = false;
  Object? _error;
  List<_ProbeSampleReport> _reports = const <_ProbeSampleReport>[];

  Future<void> _runProbeSuite() async {
    setState(() {
      _isRunning = true;
      _error = null;
    });

    try {
      final reports = <_ProbeSampleReport>[];
      for (final sample in _buildSamples()) {
        reports.add(
          _ProbeSampleReport(sample: sample, result: probeImage(sample.bytes)),
        );
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _reports = reports;
      });
    } on Object catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _error = error;
        _reports = const <_ProbeSampleReport>[];
      });
    } finally {
      if (mounted) {
        setState(() {
          _isRunning = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: colorScheme.surface,
        title: const Text('Flutter Image Probe'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _IntroCard(isRunning: _isRunning, onRun: _runProbeSuite),
          if (_error case final error?) ...[
            const SizedBox(height: 16),
            _ErrorCard(error: error),
          ],
          if (_reports.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Probe Results',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            for (final report in _reports) ...[
              _ProbeReportCard(report: report),
              const SizedBox(height: 12),
            ],
          ],
        ],
      ),
    );
  }
}

final class _IntroCard extends StatelessWidget {
  const _IntroCard({required this.isRunning, required this.onRun});

  final bool isRunning;
  final Future<void> Function() onRun;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Android native-asset verification app',
              style: textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Text(
              'This Flutter app depends on `image_probe_example`, a Dart package '
              'whose native library is built from Zig through '
              '`native_toolchain_zig`.',
              style: textTheme.bodyLarge,
            ),
            const SizedBox(height: 12),
            Text(
              'Tap the button to generate PNG, JPEG, GIF, and WebP bytes in '
              'Dart, then probe them through the Zig-backed library.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: isRunning ? null : onRun,
              icon: isRunning
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.play_arrow_rounded),
              label: Text(
                isRunning ? 'Running native probe...' : 'Run probe suite',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFFFFF1F1),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Text(
          'Native probe failed:\n$error',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }
}

final class _ProbeReportCard extends StatelessWidget {
  const _ProbeReportCard({required this.report});

  final _ProbeSampleReport report;

  @override
  Widget build(BuildContext context) {
    final result = report.result;
    final statusColor = switch (result.status) {
      ProbeStatus.ok => const Color(0xFF0F766E),
      ProbeStatus.needMoreData => const Color(0xFF9A6700),
      ProbeStatus.unsupportedFormat => const Color(0xFFB91C1C),
      ProbeStatus.malformedHeader => const Color(0xFFB45309),
    };

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    report.sample.label,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Chip(
                  label: Text(result.status.name),
                  side: BorderSide.none,
                  backgroundColor: statusColor.withValues(alpha: 0.12),
                  labelStyle: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _FactPill(
                  label: 'Expected',
                  value: report.sample.expectedFormat,
                ),
                _FactPill(label: 'Detected', value: result.format.name),
                _FactPill(
                  label: 'Size',
                  value: result.width > 0 && result.height > 0
                      ? '${result.width} × ${result.height}'
                      : 'n/a',
                ),
                _FactPill(label: 'Alpha', value: '${result.hasAlpha}'),
                _FactPill(label: 'Animated', value: '${result.isAnimated}'),
                _FactPill(label: 'Frames', value: '${result.frameCountHint}'),
                _FactPill(
                  label: 'Header bytes',
                  value: '${result.headerBytesConsumed}',
                ),
                _FactPill(
                  label: 'Payload bytes',
                  value: '${report.sample.bytes.length}',
                ),
              ],
            ),
            if (report.sample.note case final note?) ...[
              const SizedBox(height: 12),
              Text(note, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }
}

final class _FactPill extends StatelessWidget {
  const _FactPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F4EC),
        borderRadius: BorderRadius.circular(14),
      ),
      child: RichText(
        text: TextSpan(
          style: Theme.of(context).textTheme.bodyMedium,
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }
}

List<_ProbeSample> _buildSamples() {
  final image = img.Image(width: 96, height: 64);
  img.fill(image, color: img.ColorRgb8(245, 248, 250));
  img.fillRect(
    image,
    x1: 8,
    y1: 8,
    x2: 44,
    y2: 56,
    color: img.ColorRgba8(18, 120, 109, 255),
  );
  img.fillRect(
    image,
    x1: 38,
    y1: 14,
    x2: 84,
    y2: 50,
    color: img.ColorRgba8(250, 176, 5, 180),
  );

  return [
    _ProbeSample(
      label: 'PNG sample',
      expectedFormat: 'png',
      note: 'Transparent RGBA image generated in Dart.',
      bytes: Uint8List.fromList(img.encodePng(image)),
    ),
    _ProbeSample(
      label: 'JPEG sample',
      expectedFormat: 'jpeg',
      note: 'Lossy RGB encoding of the same in-memory image.',
      bytes: Uint8List.fromList(img.encodeJpg(image, quality: 86)),
    ),
    _ProbeSample(
      label: 'GIF sample',
      expectedFormat: 'gif',
      note: 'Single-frame GIF used to validate container recognition.',
      bytes: Uint8List.fromList(img.encodeGif(image)),
    ),
    _ProbeSample(
      label: 'WebP sample',
      expectedFormat: 'webp',
      note: 'WebP encoding helps verify a less common mobile container.',
      bytes: _webpVp8xBytes(
        width: image.width,
        height: image.height,
        hasAlpha: true,
      ),
    ),
    _ProbeSample(
      label: 'Invalid bytes',
      expectedFormat: 'unknown',
      note: 'This should return a non-success status instead of crashing.',
      bytes: Uint8List.fromList(<int>[0, 1, 2, 3, 4, 5, 6, 7]),
    ),
  ];
}

final class _ProbeSample {
  const _ProbeSample({
    required this.label,
    required this.expectedFormat,
    required this.bytes,
    this.note,
  });

  final String label;
  final String expectedFormat;
  final Uint8List bytes;
  final String? note;
}

final class _ProbeSampleReport {
  const _ProbeSampleReport({required this.sample, required this.result});

  final _ProbeSample sample;
  final ImageProbeResult result;
}

Uint8List _webpVp8xBytes({
  required int width,
  required int height,
  bool hasAlpha = false,
}) {
  final flags = hasAlpha ? 0x10 : 0;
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

  return Uint8List.fromList([
    ...'RIFF'.codeUnits,
    ..._u32le(chunks.length),
    ...chunks,
  ]);
}

List<int> _u24le(int value) => <int>[
  value & 0xff,
  (value >> 8) & 0xff,
  (value >> 16) & 0xff,
];

List<int> _u32le(int value) => <int>[
  value & 0xff,
  (value >> 8) & 0xff,
  (value >> 16) & 0xff,
  (value >> 24) & 0xff,
];

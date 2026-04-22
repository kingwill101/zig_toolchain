import 'package:build_runner_signal_stats_example/build_runner_signal_stats_example.dart';
import 'package:test/test.dart';

void main() {
  tearDown(() {
    defaultClipThreshold = 0.95;
  });

  test('analyzeSignal summarizes a rising signal', () {
    final summary = analyzeSignal(const [
      0.1,
      0.2,
      0.4,
      0.8,
    ], sampleRateHz: 48_000);

    expect(summary.count, equals(4));
    expect(summary.min, closeTo(0.1, 0.0001));
    expect(summary.max, closeTo(0.8, 0.0001));
    expect(summary.mean, closeTo(0.375, 0.0001));
    expect(summary.rms, closeTo(0.460977, 0.0001));
    expect(summary.trend, equals(SignalTrend.rising));
    expect(summary.clipped, isFalse);
  });

  test('peakIndex returns the largest absolute sample index', () {
    expect(peakIndex(const [0.1, -0.2, 0.4, -0.9, 0.3]), equals(3));
  });

  test('defaultClipThreshold affects clipping detection', () {
    defaultClipThreshold = 0.5;

    final summary = analyzeSignal(const [0.1, 0.55, 0.2, -0.45]);
    expect(summary.clipped, isTrue);
  });

  test('analyzeSignal classifies volatile windows', () {
    final summary = analyzeSignal(const [0.1, 0.8, 0.2, 0.9, 0.3]);
    expect(summary.trend, equals(SignalTrend.volatile));
  });
}

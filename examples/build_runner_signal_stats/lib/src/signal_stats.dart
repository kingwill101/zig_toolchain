import 'dart:ffi' as ffi;

import 'package:ffi/ffi.dart' as pkg_ffi;

import 'ffi.g.dart' as bindings;

/// Public trend enum decoupled from the generated bindings.
enum SignalTrend { falling, flat, rising, volatile }

/// Summary of a sampled signal window.
final class SignalSummary {
  const SignalSummary({
    required this.count,
    required this.min,
    required this.max,
    required this.mean,
    required this.rms,
    required this.trend,
    required this.clipped,
  });

  factory SignalSummary._fromBindings(bindings.abi_StatsSummary raw) {
    return SignalSummary(
      count: raw.count,
      min: raw.min,
      max: raw.max,
      mean: raw.mean,
      rms: raw.rms,
      trend: _trendFromBindings(raw.trend),
      clipped: raw.clipped,
    );
  }

  final int count;
  final double min;
  final double max;
  final double mean;
  final double rms;
  final SignalTrend trend;
  final bool clipped;

  @override
  String toString() {
    return 'SignalSummary('
        'count: $count, '
        'min: $min, '
        'max: $max, '
        'mean: $mean, '
        'rms: $rms, '
        'trend: $trend, '
        'clipped: $clipped'
        ')';
  }
}

/// Global clip threshold read by the exported Zig summary routine.
double get defaultClipThreshold => bindings.default_clip_threshold;
set defaultClipThreshold(double value) {
  bindings.default_clip_threshold = value;
}

/// Analyzes [samples] with the generated bindings created by `build_runner`.
SignalSummary analyzeSignal(
  List<double> samples, {
  double sampleRateHz = 44100,
}) {
  final pointer = pkg_ffi.calloc<ffi.Float>(
    samples.isEmpty ? 1 : samples.length,
  );
  try {
    final list = pointer.asTypedList(samples.isEmpty ? 1 : samples.length);
    for (var index = 0; index < samples.length; index++) {
      list[index] = samples[index];
    }

    final window = bindings.make_window(pointer, samples.length, sampleRateHz);
    return SignalSummary._fromBindings(bindings.summarize_window(window));
  } finally {
    pkg_ffi.calloc.free(pointer);
  }
}

/// Returns the index of the largest-magnitude sample.
int peakIndex(List<double> samples) {
  final pointer = pkg_ffi.calloc<ffi.Float>(
    samples.isEmpty ? 1 : samples.length,
  );
  try {
    final list = pointer.asTypedList(samples.isEmpty ? 1 : samples.length);
    for (var index = 0; index < samples.length; index++) {
      list[index] = samples[index];
    }

    return bindings.peak_index(pointer, samples.length);
  } finally {
    pkg_ffi.calloc.free(pointer);
  }
}

SignalTrend _trendFromBindings(bindings.abi_Trend value) {
  return switch (value) {
    bindings.abi_Trend.falling => SignalTrend.falling,
    bindings.abi_Trend.flat => SignalTrend.flat,
    bindings.abi_Trend.rising => SignalTrend.rising,
    bindings.abi_Trend.volatile_signal => SignalTrend.volatile,
  };
}

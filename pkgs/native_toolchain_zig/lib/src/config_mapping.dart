import 'package:code_assets/code_assets.dart';
import 'package:meta/meta.dart';

/// Maps Dart's [CodeConfig] to Zig target triples and link modes.
@internal
extension CodeConfigMapping on CodeConfig {
  /// Gets the Zig target triple for this configuration.
  String get targetTriple {
    return switch ((targetOS, targetArchitecture)) {
      // Android
      (OS.android, Architecture.arm64) => 'aarch64-linux-android',
      (OS.android, Architecture.arm) => 'arm-linux-android',
      (OS.android, Architecture.x64) => 'x86_64-linux-android',

      // iOS
      (OS.iOS, Architecture.arm64)
          when iOS.targetSdk == IOSSdk.iPhoneSimulator =>
        'aarch64-macos',
      (OS.iOS, Architecture.arm64) when iOS.targetSdk == IOSSdk.iPhoneOS =>
        'aarch64-macos',
      (OS.iOS, Architecture.arm64) => throw UnsupportedError(
        'Unknown IOSSdk: ${iOS.targetSdk}',
      ),
      (OS.iOS, Architecture.x64) => 'x86_64-macos',

      // Windows
      (OS.windows, Architecture.arm64) => 'aarch64-windows-gnu',
      (OS.windows, Architecture.x64) => 'x86_64-windows-gnu',

      // Linux
      (OS.linux, Architecture.arm64) => 'aarch64-linux-gnu',
      (OS.linux, Architecture.x64) => 'x86_64-linux-gnu',

      // macOS
      (OS.macOS, Architecture.arm64) => 'aarch64-macos',
      (OS.macOS, Architecture.x64) => 'x86_64-macos',

      (_, _) => throw UnsupportedError(
        'Unsupported target: $targetOS on $targetArchitecture',
      ),
    };
  }

  /// Gets the [LinkMode] for this configuration.
  LinkMode get linkMode {
    return switch (linkModePreference) {
      LinkModePreference.dynamic ||
      LinkModePreference.preferDynamic => DynamicLoadingBundled(),
      LinkModePreference.static ||
      LinkModePreference.preferStatic => StaticLinking(),
      _ => throw UnsupportedError(
        'Unsupported LinkModePreference: $linkModePreference',
      ),
    };
  }
}

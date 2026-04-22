import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:meta/meta.dart';
import 'package:native_toolchain_zig/src/config_mapping.dart';
import 'package:native_toolchain_zig/src/exception.dart';
import 'package:path/path.dart' as path;

/// Creates platform-specific build environment variables.
@internal
interface class BuildEnvironmentFactory {
  /// Creates a [BuildEnvironmentFactory].
  const BuildEnvironmentFactory();

  /// Creates environment variables for the given [codeConfig].
  Map<String, String> createBuildEnvVars(CodeConfig codeConfig) {
    return {
      // NOTE: XCode makes some injections into PATH that break host build
      // for Zig build scripts with build.zig.zon dependencies
      if (Platform.isMacOS) ...{
        'PATH': Platform.environment['PATH']!
            .split(':')
            .where((e) => !e.contains('Contents/Developer/'))
            .join(':'),
      },

      if (codeConfig.targetOS == OS.android)
        ...const AndroidBuildEnvironmentFactory().createBuildEnvVars(
          codeConfig: codeConfig,
        ),
    };
  }
}

/// Creates Android-specific build environment variables.
@internal
interface class AndroidBuildEnvironmentFactory {
  /// Creates an [AndroidBuildEnvironmentFactory].
  const AndroidBuildEnvironmentFactory();

  /// Creates environment variables for Android builds.
  Map<String, String> createBuildEnvVars({
    required CodeConfig codeConfig,
  }) {
    final CodeConfig(:targetTriple, :cCompiler) = codeConfig;
    if (cCompiler == null) {
      throw ZigValidationException([
        'CCompilerConfig was not provided but is required for $targetTriple',
      ]);
    }

    String getBinaryPath(String binaryName, {String windowsSuffix = 'cmd'}) {
      final compilerBinariesDir = path.dirname(
        path.fromUri(cCompiler.compiler),
      );
      final binaryPath = path.join(
        compilerBinariesDir,
        (OS.current == OS.windows) ? '$binaryName.$windowsSuffix' : binaryName,
      );

      if (!File(binaryPath).existsSync()) {
        throw ZigValidationException([
          'Binary $binaryPath not found; is your installed NDK too old?',
        ]);
      }

      return binaryPath;
    }

    final targetTripleEnvVar = targetTriple.replaceAll('-', '_');
    final ndkTargetTriple = switch (targetTriple) {
      // NOTE: sometimes the Zig and NDK target triples do not match.
      'arm-linux-android' => 'armv7a-linux-androideabi',
      _ => targetTriple,
    };

    // NOTE: we need to point to NDK >=27 vended LLVM for Android.
    // The `${ndkTargetTriple}35-clang`s were introduced in NDK 27,
    // so using these binaries:
    // 1. Ensures we are using a compatible NDK
    // 2. Also fixes build issues when just using the `clang`s directly
    const apiTarget = '35';
    final clangPath = getBinaryPath('$ndkTargetTriple$apiTarget-clang');
    final clangPpPath = getBinaryPath('$ndkTargetTriple$apiTarget-clang++');
    final ranlibPath = getBinaryPath('llvm-ranlib', windowsSuffix: 'exe');

    return {
      'AR_$targetTripleEnvVar': path.fromUri(cCompiler.archiver),
      'CC_$targetTripleEnvVar': clangPath,
      'CXX_$targetTripleEnvVar': clangPpPath,
      'RANLIB_$targetTripleEnvVar': ranlibPath,
      'CC': clangPath,
      'CXX': clangPpPath,
      'AR': path.fromUri(cCompiler.archiver),
    };
  }
}

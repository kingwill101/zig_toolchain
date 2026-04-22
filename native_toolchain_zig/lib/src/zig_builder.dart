import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:logging/logging.dart';
import 'package:native_toolchain_zig/src/build_environment.dart';
import 'package:native_toolchain_zig/src/build_runner.dart';
import 'package:native_toolchain_zig/src/crate_resolver.dart';
import 'package:native_toolchain_zig/src/dependency_discoverer.dart';
import 'package:native_toolchain_zig/src/manifest_parsing.dart';
import 'package:native_toolchain_zig/src/process_runner.dart';
import 'package:native_toolchain_zig/src/zig_project_validator.dart';

export 'package:native_toolchain_zig/src/exception.dart';

/// The optimization profile used when invoking `zig build`.
///
/// [release] maps to Zig's `ReleaseFast` mode and is the default for package
/// builds. [debug] maps to Zig's `Debug` mode and is mainly useful while
/// debugging native code or inspecting generated artifacts locally.
enum BuildMode {
  /// Builds with Zig's `ReleaseFast` optimization mode.
  release,

  /// Builds with Zig's `Debug` optimization mode.
  debug;

  /// The Zig optimize flag value for this build mode.
  String get zigOptimizeFlag => switch (this) {
        BuildMode.release => 'ReleaseFast',
        BuildMode.debug => 'Debug',
      };
}

/// A build-hook [Builder] that compiles a Zig project with `zig build`.
///
/// [ZigBuilder] is the main entry point for the package's build-hook workflow.
/// It expects a Zig project containing `build.zig` and `build.zig.zon`, usually
/// under `zig/`, and reports the built dynamic library back to Dart's native
/// asset system.
///
/// In a typical package, this type is used from `hook/build.dart`:
///
/// ```dart
/// import 'package:hooks/hooks.dart';
/// import 'package:native_toolchain_zig/native_toolchain_zig.dart';
///
/// void main(List<String> args) async {
///   await build(args, (input, output) async {
///     await ZigBuilder(
///       assetName: 'src/ffi.g.dart',
///     ).run(input: input, output: output);
///   });
/// }
/// ```
///
/// The builder resolves the Zig project directory, validates the project
/// metadata, configures platform-specific environment variables, invokes
/// `zig build`, and emits the produced library as a native asset.
final class ZigBuilder implements Builder {
  /// Creates a [ZigBuilder] with the supplied configuration.
  const ZigBuilder({
    required this.assetName,
    this.buildPath,
    this.buildMode = BuildMode.release,
    this.extraZigBuildArgs = const <String>[],
    this.extraZigEnvironmentVariables = const <String, String>{},
  });

  /// The name of the native asset emitted by this build.
  ///
  /// In most packages this matches the generated Dart bindings path under
  /// `lib/`, for example `src/ffi.g.dart`.
  final String assetName;

  /// The path from the Dart package root to the Zig project directory.
  ///
  /// The directory must contain a `build.zig` and a `build.zig.zon`. If this
  /// is omitted, the builder searches `zig/`, then `native/`, then `src/`.
  final String? buildPath;

  /// The optimization profile used for `zig build`.
  ///
  /// Leave this as [BuildMode.release] for normal package builds. Use
  /// [BuildMode.debug] when you need debug-friendly native output.
  final BuildMode buildMode;

  /// Extra arguments appended to the `zig build` invocation.
  ///
  /// Most packages do not need this. It is useful when your `build.zig`
  /// exposes custom flags or steps that the default invocation should include.
  final List<String> extraZigBuildArgs;

  /// Extra environment variables passed through to `zig build`.
  ///
  /// Most packages do not need this. It is useful when your Zig build or a
  /// dependency requires additional configuration from the environment.
  final Map<String, String> extraZigEnvironmentVariables;

  /// Runs the full Zig build pipeline for this package.
  ///
  /// This validates the configured Zig project, invokes `zig build`, discovers
  /// the resulting library, and emits a [CodeAsset] for the produced native
  /// artifact.
  @override
  Future<void> run({
    required BuildInput input,
    required BuildOutputBuilder output,
    List<AssetRouting> assetRouting = const [ToAppBundle()],
    Logger? logger,
  }) {
    logger ??= _createDefaultLogger();
    final processRunner = ProcessRunner(logger);
    const crateResolver = CrateResolver();
    final zigZonParser = ZigZonParser(logger);
    const buildEnvironmentFactory = BuildEnvironmentFactory();
    final zigProjectValidator = ZigProjectValidator(
      zigZonParser: zigZonParser,
    );

    return ZigBuildRunner(
      config: this,
      logger: logger,
      processRunner: processRunner,
      crateResolver: crateResolver,
      buildEnvironmentFactory: buildEnvironmentFactory,
      zigProjectValidator: zigProjectValidator,
      dependencyDiscoverer: const DependencyDiscoverer(),
    ).run(input: input, output: output, assetRouting: assetRouting);
  }
}

Logger _createDefaultLogger() {
  return Logger.detached('ZigBuilder')
    ..level = Level.CONFIG
    ..onRecord.listen((record) {
      final output = record.level >= Level.WARNING ? stderr : stdout;

      // NOTE: this is an unreadable mess with cascade notation
      // ignore: cascade_invocations
      output.writeln(record);

      if (record.error != null) {
        output.writeln(record.error);
      }
      if (record.stackTrace != null) {
        output.writeln(record.stackTrace);
      }
    });
}

import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:logging/logging.dart';
import 'package:native_toolchain_zig/src/build_environment.dart';
import 'package:native_toolchain_zig/src/build_runner.dart';
import 'package:native_toolchain_zig/src/crate_resolver.dart';
import 'package:native_toolchain_zig/src/dependency_discoverer.dart';
import 'package:native_toolchain_zig/src/process_runner.dart';
import 'package:native_toolchain_zig/src/toml_parsing.dart';
import 'package:native_toolchain_zig/src/zig_config_validator.dart';

export 'package:native_toolchain_zig/src/exception.dart';

/// The mode to build the Zig project with.
enum BuildMode {
  /// Build in release mode; optimized for performance (`ReleaseFast`)
  release,

  /// Build in debug mode; optimized for debugging (`Debug`)
  debug;

  /// The Zig optimize flag value for this build mode.
  String get zigOptimizeFlag => switch (this) {
        BuildMode.release => 'ReleaseFast',
        BuildMode.debug => 'Debug',
      };
}

/// Builds a Zig project via `zig build`.
final class ZigBuilder implements Builder {
  /// Creates a [ZigBuilder] with the supplied configuration.
  const ZigBuilder({
    required this.assetName,
    this.buildPath,
    this.buildMode = BuildMode.release,
    this.extraZigBuildArgs = const <String>[],
    this.extraZigEnvironmentVariables = const <String, String>{},
  });

  /// The name of the native asset to build.
  ///
  /// For an example, this will often look like: `'src/my_bindings.dart'`
  final String assetName;

  /// The path, from the root of your Dart project, to the Zig project.
  /// A `zig.toml` and `build.zig.zon` are expected at this location.
  ///
  /// If not specified, first tries `zig`, then `native`, then `src`.
  final String? buildPath;

  /// The mode to build the project with.
  ///
  /// You normally should leave this as the default, [BuildMode.release],
  /// unless you have a _very_ strong reason not to.
  final BuildMode buildMode;

  /// Extra arguments passed to `zig build`. Often not needed.
  final List<String> extraZigBuildArgs;

  /// Extra environment variables to set for `zig build`. Often not needed.
  final Map<String, String> extraZigEnvironmentVariables;

  /// Runs the entire Zig build process, including:
  /// - Pre-build validation checks
  /// - Running `zig build`
  /// - Outputting a [CodeAsset] with the resultant library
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
    final tomlDocumentWrapperFactory = TomlDocumentWrapperFactory(logger);
    final zigTomlParser = ZigTomlParser(
      logger,
      tomlDocumentWrapperFactory,
    );
    final zigZonParser = ZigZonParser(logger);
    const buildEnvironmentFactory = BuildEnvironmentFactory();
    final zigConfigValidator = ZigConfigValidator(
      toolchainTomlParser: zigTomlParser,
      zigZonParser: zigZonParser,
    );

    return ZigBuildRunner(
      config: this,
      logger: logger,
      processRunner: processRunner,
      crateResolver: crateResolver,
      buildEnvironmentFactory: buildEnvironmentFactory,
      zigConfigValidator: zigConfigValidator,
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

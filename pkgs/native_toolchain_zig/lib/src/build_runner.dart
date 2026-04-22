import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:logging/logging.dart';
import 'package:meta/meta.dart';
import 'package:native_toolchain_zig/src/build_environment.dart';
import 'package:native_toolchain_zig/src/config_mapping.dart';
import 'package:native_toolchain_zig/src/crate_resolver.dart';
import 'package:native_toolchain_zig/src/dependency_discoverer.dart';
import 'package:native_toolchain_zig/src/process_runner.dart';
import 'package:native_toolchain_zig/src/zig_builder.dart';
import 'package:native_toolchain_zig/src/zig_config_validator.dart';
import 'package:path/path.dart' as path;

/// Orchestrates the Zig build process.
@internal
interface class ZigBuildRunner {
  /// Creates a [ZigBuildRunner].
  const ZigBuildRunner({
    required this.config,
    required this.logger,
    required this.crateResolver,
    required this.processRunner,
    required this.buildEnvironmentFactory,
    required this.zigConfigValidator,
    required this.dependencyDiscoverer,
  });

  /// The builder configuration.
  final ZigBuilder config;

  /// The logger instance.
  final Logger logger;

  /// The crate resolver.
  final CrateResolver crateResolver;

  /// The process runner.
  final ProcessRunner processRunner;

  /// The build environment factory.
  final BuildEnvironmentFactory buildEnvironmentFactory;

  /// The Zig config validator.
  final ZigConfigValidator zigConfigValidator;

  /// The dependency discoverer.
  final DependencyDiscoverer dependencyDiscoverer;

  /// Runs the entire Zig build process.
  Future<void> run({
    required BuildInput input,
    required BuildOutputBuilder output,
    required List<AssetRouting> assetRouting,
  }) async {
    logger
      ..info('Starting build of Zig code assets')
      ..config(input)
      ..config(Platform.environment);

    if (!input.config.buildCodeAssets) {
      logger.info(
        'buildCodeAssets is false; '
        'skipping build of Zig code assets',
      );
      return;
    }

    logger.info('Gathering all data required for the build');
    final codeConfig = input.config.code;
    final CodeConfig(:targetOS, :targetTriple, :linkMode) = codeConfig;
    final ZigBuilder(
      :assetName,
      :buildPath,
      :extraZigBuildArgs,
      :extraZigEnvironmentVariables,
      :buildMode,
    ) = config;

    final buildDirectory = crateResolver.resolveCrateDirectory(
      rootPath: path.fromUri(input.packageRoot),
      cratePathOptions:
          buildPath != null ? [buildPath] : ['zig', 'native', 'src'],
    );

    final outputDir = path.join(path.fromUri(input.outputDirectory), 'build');
    final toolchainTomlPath = path.join(buildDirectory.path, 'zig.toml');
    final zigZonPath = path.join(buildDirectory.path, 'build.zig.zon');

    final (:packageName, :toolchainChannel) =
        zigConfigValidator.fetchAndValidateZigInfo(
      toolchainTomlPath: toolchainTomlPath,
      zigZonPath: zigZonPath,
      targetTriple: targetTriple,
    );

    logger.info('Ensuring $toolchainChannel is installed via zigup');
    await ensureToolchainDownloaded(buildDirectory.path);

    logger.info('Running zig build');
    await processRunner.invokeZig(
      [
        'build',
        '--prefix',
        outputDir,
        '-Dtarget=$targetTriple',
        '-Doptimize=${buildMode.zigOptimizeFlag}',
        ...extraZigBuildArgs,
      ],
      workingDirectory: buildDirectory.path,
      environment: {
        ...buildEnvironmentFactory.createBuildEnvVars(codeConfig),
        ...extraZigEnvironmentVariables,
      },
    );

    final binaryFilePath = path.join(
      outputDir,
      'lib',
      _getBinaryFileName(packageName, linkMode),
    );

    // NOTE: re-run build whenever any of the dependencies change
    final dDepFile = path.join(outputDir, 'build.d');
    output.dependencies.addAll(
      dependencyDiscoverer
          .discover(dDepFile)
          .map(Uri.file),
    );

    for (final routing in assetRouting) {
      output.assets.code.add(
        CodeAsset(
          package: input.packageName,
          name: assetName,
          linkMode: linkMode,
          file: path.toUri(binaryFilePath),
        ),
        routing: routing,
      );
    }
  }

  /// Ensures the Zig toolchain is installed.
  Future<void> ensureToolchainDownloaded(String buildDirectory) async {
    // NOTE: invoking zig automatically installs the toolchain via zigup
    // if it's not already installed (when using the system's zigup).
    final output = await processRunner.invokeZig(
      ['version'],
      workingDirectory: buildDirectory,
    );
    logger.config(output);
  }

  /// Gets the binary file name for the platform and link mode.
  static String _getBinaryFileName(String packageName, LinkMode linkMode) {
    final baseName = packageName.replaceAll('-', '_');
    switch (linkMode) {
      case DynamicLoadingBundled():
        if (Platform.isWindows) {
          return '$baseName.dll';
        } else if (Platform.isMacOS) {
          return 'lib$baseName.dylib';
        } else {
          return 'lib$baseName.so';
        }
      case StaticLinking():
        if (Platform.isWindows) {
          return '$baseName.lib';
        } else {
          return 'lib$baseName.a';
        }
      default:
        throw UnsupportedError('Unsupported link mode: $linkMode');
    }
  }
}

import 'dart:io';
import 'dart:isolate';

import 'package:build/build.dart';
import 'package:native_toolchain_zig/src/bindings_generator.dart';
import 'package:path/path.dart' as path;
import 'package:yaml/yaml.dart';

/// `build_runner` adapter for the shared Zig bindings generator core.
final class ZigBindingsBuilder implements Builder {
  /// Creates a builder adapter.
  const ZigBindingsBuilder(this.options);

  /// Raw builder options from `build.yaml`.
  final BuilderOptions options;

  static const _inputExtension = '.zig_bindings.yaml';
  static const _outputExtension = '.g.dart';

  @override
  Map<String, List<String>> get buildExtensions => const {
    _inputExtension: [_outputExtension],
  };

  @override
  Future<void> build(BuildStep buildStep) async {
    final configSource = await buildStep.readAsString(buildStep.inputId);
    final config = _BindingsBuilderConfig.fromYaml(
      configSource,
      defaults: options.config,
    );
    final packageRoot = await _resolvePackageRoot(buildStep.inputId.package);
    final outputId = _outputIdFor(buildStep.inputId);

    final result = await generateBindingsSource(
      ZigBindingsOptions(
        packageRoot: packageRoot,
        output: outputId.path,
        zigDirectory: config.zigDirectory,
        rootSourceFile: config.rootSourceFile,
        assetId: config.assetId,
      ),
    );

    await _trackDependencies(
      buildStep: buildStep,
      packageRoot: packageRoot,
      dependencyPaths: result.dependencies,
    );
    await buildStep.writeAsString(outputId, result.source);
  }

  static AssetId _outputIdFor(AssetId inputId) {
    final outputPath =
        '${inputId.path.substring(
          0,
          inputId.path.length - _inputExtension.length,
        )}$_outputExtension';
    return AssetId(inputId.package, outputPath);
  }
}

final class _BindingsBuilderConfig {
  const _BindingsBuilderConfig({
    this.zigDirectory,
    this.rootSourceFile,
    this.assetId,
  });

  factory _BindingsBuilderConfig.fromYaml(
    String source, {
    required Map<String, dynamic> defaults,
  }) {
    final dynamic decodedYaml = source.trim().isEmpty ? null : loadYaml(source);
    if (decodedYaml != null && decodedYaml is! YamlMap) {
      throw StateError(
        'Expected the Zig bindings config asset to contain a YAML map.',
      );
    }
    final yamlMap = decodedYaml is YamlMap ? decodedYaml : null;

    return _BindingsBuilderConfig(
      zigDirectory: _readConfigString(
        yamlMap,
        defaults,
        const ['zig_dir', 'zig_directory'],
      ),
      rootSourceFile: _readConfigString(
        yamlMap,
        defaults,
        const ['root_source_file'],
      ),
      assetId: _readConfigString(yamlMap, defaults, const ['asset_id']),
    );
  }

  final String? zigDirectory;
  final String? rootSourceFile;
  final String? assetId;
}

String? _readConfigString(
  YamlMap? yamlMap,
  Map<String, dynamic> defaults,
  List<String> keys,
) {
  for (final key in keys) {
    final yamlValue = yamlMap?[key];
    if (yamlValue is String && yamlValue.trim().isNotEmpty) {
      return yamlValue.trim();
    }

    final defaultValue = defaults[key];
    if (defaultValue is String && defaultValue.trim().isNotEmpty) {
      return defaultValue.trim();
    }
  }

  return null;
}

Future<String> _resolvePackageRoot(String packageName) async {
  final libUri = await Isolate.resolvePackageUri(
    Uri.parse('package:$packageName/'),
  );
  if (libUri != null) {
    final libDirectory = Directory.fromUri(libUri).path;
    return path.normalize(path.dirname(libDirectory));
  }

  return path.normalize(Directory.current.path);
}

Future<void> _trackDependencies({
  required BuildStep buildStep,
  required String packageRoot,
  required List<String> dependencyPaths,
}) async {
  final sortedDependencies = [...dependencyPaths]..sort();

  for (final dependencyPath in sortedDependencies) {
    final normalizedDependencyPath = path.normalize(dependencyPath);
    final isInsidePackage =
        normalizedDependencyPath == packageRoot ||
        path.isWithin(packageRoot, normalizedDependencyPath);
    if (!isInsidePackage) {
      continue;
    }

    final relativePath = path.relative(
      normalizedDependencyPath,
      from: packageRoot,
    );
    final assetId = AssetId(
      buildStep.inputId.package,
      path.url.normalize(relativePath.replaceAll(path.separator, '/')),
    );

    if (await buildStep.canRead(assetId)) {
      await buildStep.readAsString(assetId);
    }
  }
}

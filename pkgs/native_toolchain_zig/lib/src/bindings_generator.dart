import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ffigen/ffigen.dart';
import 'package:logging/logging.dart';
import 'package:native_toolchain_zig/src/crate_resolver.dart';
import 'package:path/path.dart' as path;

/// Configuration for generating Dart FFI bindings from a Zig package.
final class ZigBindingsOptions {
  /// Creates a bindings generation request.
  const ZigBindingsOptions({
    required this.packageRoot,
    required this.output,
    this.zigDirectory,
    this.assetId,
    this.watch = false,
  });

  /// Package root used for path resolution and asset ID inference.
  final String packageRoot;

  /// Output Dart file path, absolute or relative to [packageRoot].
  final String output;

  /// Optional Zig project directory, absolute or relative to [packageRoot].
  final String? zigDirectory;

  /// Optional override for the generated `@DefaultAsset(...)` import ID.
  final String? assetId;

  /// Whether to keep watching the Zig directory and regenerate on changes.
  final bool watch;
}

/// Generates bindings once for the supplied Zig package.
Future<void> generateBindings(
  ZigBindingsOptions options, {
  Logger? logger,
}) async {
  logger ??= _createLogger();
  await _generateBindingsOnce(options, logger);
}

/// Regenerates bindings whenever files under the Zig directory change.
Future<void> watchBindings(
  ZigBindingsOptions options, {
  Logger? logger,
  Duration pollInterval = const Duration(seconds: 1),
}) async {
  logger ??= _createLogger();

  final zigDirectory = _resolveZigDirectory(options);
  var lastFingerprint = _directoryFingerprint(zigDirectory);

  await _generateBindingsOnce(options, logger);
  stdout.writeln('Watching ${zigDirectory.path} for Zig binding changes...');

  while (true) {
    await Future<void>.delayed(pollInterval);

    final currentFingerprint = _directoryFingerprint(zigDirectory);
    if (currentFingerprint == lastFingerprint) {
      continue;
    }

    lastFingerprint = currentFingerprint;
    stdout.writeln('Change detected; regenerating bindings...');

    try {
      await _generateBindingsOnce(options, logger);
    } on Object catch (error, stackTrace) {
      stderr
        ..writeln(error)
        ..writeln(stackTrace);
    }
  }
}

Future<void> _generateBindingsOnce(
  ZigBindingsOptions options,
  Logger logger,
) async {
  final packageRoot = path.normalize(path.absolute(options.packageRoot));
  final zigDirectory = _resolveZigDirectory(options);
  final outputPath = _resolveOutputPath(
    packageRoot: packageRoot,
    output: options.output,
  );
  final outputFile = File(outputPath);
  final ffigenOutputDirectory = Directory(
    path.join(
      packageRoot,
      '.dart_tool',
      'native_toolchain_zig',
      'bindings',
      'zig-out',
    ),
  );

  if (ffigenOutputDirectory.existsSync()) {
    await ffigenOutputDirectory.delete(recursive: true);
  }
  await ffigenOutputDirectory.create(recursive: true);
  await outputFile.parent.create(recursive: true);

  stdout.writeln('Building emitted C from ${zigDirectory.path}...');
  await _runProcess('zig', [
    'build',
    '-Dofmt=c',
    '--prefix',
    ffigenOutputDirectory.path,
  ], workingDirectory: zigDirectory.path);

  final emittedCFile = _findSingleEmittedCFile(
    Directory(path.join(ffigenOutputDirectory.path, 'lib')),
  );
  final emittedCSource = await emittedCFile.readAsString();
  final exportedApi = ExportedApi.parse(emittedCSource);

  if (exportedApi.functions.isEmpty && exportedApi.globals.isEmpty) {
    throw StateError(
      'No exported Zig declarations were discovered in ${emittedCFile.path}. '
      'Expected `export fn` or exported globals in the root module.',
    );
  }

  final assetId =
      options.assetId ??
      _defaultAssetId(packageRoot: packageRoot, outputPath: outputPath);

  stdout.writeln(
    'Generating bindings for '
    '${exportedApi.functions.length} function(s), '
    '${exportedApi.globals.length} global(s), and '
    '${exportedApi.referencedTypeCount} ABI type(s)...',
  );

  FfiGenerator(
    headers: Headers(
      entryPoints: [emittedCFile.uri],
      compilerOptions: await _ffigenCompilerOptions(),
    ),
    output: Output(
      dartFile: outputFile.uri,
      preamble: '// ignore_for_file: type=lint, unused_import',
      style: NativeExternalBindings(assetId: assetId),
    ),
    functions: Functions.includeSet(exportedApi.functions),
    globals: Globals.includeSet(exportedApi.globals),
    structs: Structs(
      include: Declarations.includeSet(exportedApi.structs),
      rename: Declarations.renameWithMap(exportedApi.structRenames),
      dependencies: CompoundDependencies.full,
    ),
    unions: Unions(
      include: Declarations.includeSet(exportedApi.unions),
      rename: Declarations.renameWithMap(exportedApi.unionRenames),
      dependencies: CompoundDependencies.full,
    ),
    enums: Enums(
      include: Declarations.includeSet(exportedApi.enums),
      rename: Declarations.renameWithMap(exportedApi.enumRenames),
    ),
    typedefs: Typedefs(
      include: Declarations.includeSet(exportedApi.typedefs),
      rename: Declarations.renameWithMap(exportedApi.typedefRenames),
    ),
  ).generate(logger: logger);

  stdout.writeln('Wrote ${outputFile.path}');
}

Directory _resolveZigDirectory(ZigBindingsOptions options) {
  final packageRoot = path.normalize(path.absolute(options.packageRoot));
  final zigDirectory = options.zigDirectory;

  if (zigDirectory != null) {
    return Directory(
      path.normalize(
        path.isAbsolute(zigDirectory)
            ? zigDirectory
            : path.join(packageRoot, zigDirectory),
      ),
    );
  }

  return const CrateResolver().resolveCrateDirectory(
    rootPath: packageRoot,
    cratePathOptions: ['zig', 'native', 'src'],
  );
}

String _resolveOutputPath({
  required String packageRoot,
  required String output,
}) {
  final resolved = path.normalize(
    path.isAbsolute(output) ? output : path.join(packageRoot, output),
  );

  if (resolved != packageRoot && !path.isWithin(packageRoot, resolved)) {
    throw StateError('Output path must be inside the package root: $resolved');
  }

  return resolved;
}

String _defaultAssetId({
  required String packageRoot,
  required String outputPath,
}) {
  final relativeOutputPath = path.relative(outputPath, from: packageRoot);
  final libPrefix = 'lib${path.separator}';

  if (relativeOutputPath != 'lib' &&
      !relativeOutputPath.startsWith(libPrefix)) {
    throw StateError(
      'Could not infer a native asset ID for $relativeOutputPath. '
      'Pass --asset-id explicitly, or write bindings under lib/.',
    );
  }

  final packageName = _readPackageName(packageRoot);
  final importPath = path
      .relative(outputPath, from: path.join(packageRoot, 'lib'))
      .replaceAll(path.separator, '/');

  return 'package:$packageName/$importPath';
}

String _readPackageName(String packageRoot) {
  final pubspecContents = File(
    path.join(packageRoot, 'pubspec.yaml'),
  ).readAsStringSync();
  final match = RegExp(
    r'''^name:\s*['"]?([A-Za-z0-9_]+)['"]?\s*$''',
    multiLine: true,
  ).firstMatch(pubspecContents);

  if (match == null) {
    throw StateError(
      'Could not read the package name from $packageRoot/pubspec.yaml.',
    );
  }

  return match.group(1)!;
}

File _findSingleEmittedCFile(Directory emittedLibDirectory) {
  final emittedCFiles = emittedLibDirectory
      .listSync()
      .whereType<File>()
      .where((file) => file.path.endsWith('.c'))
      .toList();

  if (emittedCFiles.isEmpty) {
    throw StateError(
      'zig build did not emit a C translation unit in '
      '${emittedLibDirectory.path}.',
    );
  }

  if (emittedCFiles.length > 1) {
    final files = emittedCFiles.map((file) => file.path).join(', ');
    throw StateError(
      'Expected exactly one emitted C file, found ${emittedCFiles.length}: '
      '$files',
    );
  }

  return emittedCFiles.single;
}

Future<List<String>> _ffigenCompilerOptions() async {
  final zigEnvOutput = await _runProcess('zig', ['env']);
  final zigLibDirMatch = RegExp(
    r'\.lib_dir = "([^"]+)"',
  ).firstMatch(zigEnvOutput);

  if (zigLibDirMatch == null) {
    throw StateError('Could not determine Zig lib_dir from `zig env`.');
  }

  final clangProcess = await Process.start('clang', [
    '-E',
    '-x',
    'c',
    '-',
    '-v',
  ]);
  await clangProcess.stdin.close();

  final stderr = await utf8.decoder.bind(clangProcess.stderr).join();
  final exitCode = await clangProcess.exitCode;

  if (exitCode != 0) {
    throw ProcessException(
      'clang',
      ['-E', '-x', 'c', '-', '-v'],
      stderr,
      exitCode,
    );
  }

  final compilerOptions = <String>[
    '-I${zigLibDirMatch.group(1)!}',
    ..._parseClangIncludeOptions(stderr),
  ];
  return compilerOptions;
}

List<String> _parseClangIncludeOptions(String stderr) {
  const startMarker = '#include <...> search starts here:';
  const endMarker = 'End of search list.';

  final startIndex = stderr.indexOf(startMarker);
  if (startIndex == -1) {
    throw StateError('Could not find Clang include search paths.');
  }

  final lines = LineSplitter.split(
    stderr.substring(startIndex + startMarker.length),
  );
  final options = <String>[];

  for (final line in lines) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) {
      continue;
    }
    if (trimmed == endMarker) {
      break;
    }

    const frameworkSuffix = ' (framework directory)';
    if (trimmed.endsWith(frameworkSuffix)) {
      final frameworkPath = trimmed.substring(
        0,
        trimmed.length - frameworkSuffix.length,
      );
      options.add('-F$frameworkPath');
      continue;
    }

    options.add('-I$trimmed');
  }

  if (options.isEmpty) {
    throw StateError('Clang reported no include search paths.');
  }

  return options;
}

String _directoryFingerprint(Directory root) {
  final files = <String>[];
  final pending = <Directory>[root];

  while (pending.isNotEmpty) {
    final current = pending.removeLast();

    for (final entity in current.listSync(followLinks: false)) {
      final relativePath = path.relative(entity.path, from: root.path);
      final firstSegment = path.split(relativePath).first;

      if (_ignoredWatchDirectories.contains(firstSegment)) {
        continue;
      }

      if (entity is Directory) {
        pending.add(entity);
        continue;
      }

      if (entity is! File) {
        continue;
      }

      final stat = entity.statSync();
      files.add(
        '$relativePath:${stat.modified.microsecondsSinceEpoch}:${stat.size}',
      );
    }
  }

  files.sort();
  return files.join('|');
}

Future<String> _runProcess(
  String executable,
  List<String> arguments, {
  String? workingDirectory,
}) async {
  final result = await Process.run(
    executable,
    arguments,
    workingDirectory: workingDirectory,
  );

  if (result.exitCode != 0) {
    throw ProcessException(
      executable,
      arguments,
      '${result.stdout}${result.stderr}',
      result.exitCode,
    );
  }

  return '${result.stdout}';
}

Logger _createLogger() {
  return Logger.detached('native_toolchain_zig.bindings')
    ..level = Level.SEVERE
    ..onRecord.listen((record) {
      stderr.writeln('${record.level.name}: ${record.message}');
      if (record.error != null) {
        stderr.writeln(record.error);
      }
      if (record.stackTrace != null) {
        stderr.writeln(record.stackTrace);
      }
    });
}

const _ignoredWatchDirectories = <String>{'.zig-cache', 'zig-out'};

/// Exported ABI discovered from Zig's emitted C output.
final class ExportedApi {
  /// Creates an exported API description.
  const ExportedApi({
    required this.functions,
    required this.globals,
    required this.structs,
    required this.unions,
    required this.enums,
    required this.typedefs,
    required this.structRenames,
    required this.unionRenames,
    required this.enumRenames,
    required this.typedefRenames,
  });

  /// Parses emitted C and extracts the exported declarations ffigen needs.
  factory ExportedApi.parse(String emittedCSource) {
    final structNames = <String>{};
    final unionNames = <String>{};
    final enumNames = <String>{};
    final typedefNames = <String>{};

    for (final match in _rootStructPattern.allMatches(emittedCSource)) {
      structNames.add(match.group(1)!);
    }
    for (final match in _rootUnionPattern.allMatches(emittedCSource)) {
      unionNames.add(match.group(1)!);
    }
    for (final match in _rootEnumPattern.allMatches(emittedCSource)) {
      enumNames.add(match.group(1)!);
    }
    for (final match in _rootTypedefPattern.allMatches(emittedCSource)) {
      typedefNames.add(match.group(1)!);
    }

    final exportedFunctions = <String>{};
    final exportedGlobals = <String>{};
    final referencedStructs = <String>{};
    final referencedUnions = <String>{};
    final referencedEnums = <String>{};
    final referencedTypedefs = <String>{};

    final lines = const LineSplitter().convert(emittedCSource);
    for (var index = 0; index < lines.length - 1; index++) {
      final defineMatch = _rootDefinePattern.firstMatch(lines[index]);
      if (defineMatch == null) {
        continue;
      }

      final publicName = defineMatch.group(2)!;
      final declarationLine = lines[index + 1].trim();
      if (!declarationLine.startsWith('zig_extern ')) {
        continue;
      }

      final functionPattern = RegExp(
        r'\b' + RegExp.escape(publicName) + r'\s*\(',
      );
      if (functionPattern.hasMatch(declarationLine)) {
        exportedFunctions.add(publicName);
      } else {
        exportedGlobals.add(publicName);
      }

      for (final match in _rootTypeReferencePattern.allMatches(
        declarationLine,
      )) {
        final rootName = match.group(1)!;
        if (structNames.contains(rootName)) {
          referencedStructs.add(rootName);
        } else if (unionNames.contains(rootName)) {
          referencedUnions.add(rootName);
        } else if (enumNames.contains(rootName)) {
          referencedEnums.add(rootName);
        } else if (typedefNames.contains(rootName)) {
          referencedTypedefs.add(rootName);
        }
      }

      for (final typedefName in typedefNames) {
        final typedefPattern = RegExp(
          r'\b' + RegExp.escape(typedefName) + r'\b',
        );
        if (typedefPattern.hasMatch(declarationLine)) {
          referencedTypedefs.add(typedefName);
        }
      }
    }

    return ExportedApi(
      functions: exportedFunctions,
      globals: exportedGlobals,
      structs: referencedStructs,
      unions: referencedUnions,
      enums: referencedEnums,
      typedefs: referencedTypedefs,
      structRenames: {
        for (final name in structNames) name: sanitizeRootName(name),
      },
      unionRenames: {
        for (final name in unionNames) name: sanitizeRootName(name),
      },
      enumRenames: {for (final name in enumNames) name: sanitizeRootName(name)},
      typedefRenames: {
        for (final name in typedefNames) name: sanitizeRootName(name),
      },
    );
  }

  /// Exported function names.
  final Set<String> functions;

  /// Exported global variable names.
  final Set<String> globals;

  /// Referenced root struct names.
  final Set<String> structs;

  /// Referenced root union names.
  final Set<String> unions;

  /// Referenced root enum names.
  final Set<String> enums;

  /// Referenced root typedef names.
  final Set<String> typedefs;

  /// Struct rename map from emitted root names to stable Dart names.
  final Map<String, String> structRenames;

  /// Union rename map from emitted root names to stable Dart names.
  final Map<String, String> unionRenames;

  /// Enum rename map from emitted root names to stable Dart names.
  final Map<String, String> enumRenames;

  /// Typedef rename map from emitted root names to stable Dart names.
  final Map<String, String> typedefRenames;

  /// Number of ABI types referenced by exported functions or globals.
  int get referencedTypeCount =>
      structs.length + unions.length + enums.length + typedefs.length;

  static final _rootDefinePattern = RegExp(
    r'^#define (root_[A-Za-z0-9_]+__\d+) ([A-Za-z_][A-Za-z0-9_]*)$',
  );
  static final _rootStructPattern = RegExp(
    r'\bstruct\s+(root_[A-Za-z0-9_]+__\d+)\b',
  );
  static final _rootUnionPattern = RegExp(
    r'\bunion\s+(root_[A-Za-z0-9_]+__\d+)\b',
  );
  static final _rootEnumPattern = RegExp(
    r'\benum\s+(root_[A-Za-z0-9_]+__\d+)\b',
  );
  static final _rootTypedefPattern = RegExp(
    r'\btypedef\b[^\n;]*\b(root_[A-Za-z0-9_]+__\d+)\s*;',
  );
  static final _rootTypeReferencePattern = RegExp(
    r'\b(?:struct|union|enum)\s+(root_[A-Za-z0-9_]+__\d+)\b',
  );
}

/// Strips Zig's emitted `root_` prefix and numeric suffix from a type name.
String sanitizeRootName(String rootName) {
  return rootName
      .replaceFirst(RegExp('^root_'), '')
      .replaceFirst(RegExp(r'__\d+$'), '');
}

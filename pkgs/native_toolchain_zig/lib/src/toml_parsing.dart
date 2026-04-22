import 'dart:io';

import 'package:logging/logging.dart';
import 'package:meta/meta.dart';
import 'package:native_toolchain_zig/src/exception.dart';
import 'package:toml/toml.dart';

/// Factory for safely parsing TOML documents with error handling.
@internal
interface class TomlDocumentWrapperFactory {
  /// Creates a [TomlDocumentWrapperFactory] with the provided logger.
  const TomlDocumentWrapperFactory(this.logger);

  /// The logger instance for recording parsing details.
  final Logger logger;

  /// Parses a TOML file and wraps it for safe access.
  TomlDocumentWrapper parseFile(String filePath) =>
      TomlDocumentWrapper(logger, filePath, TomlDocument.loadSync(filePath));
}

/// Wrapper around a [TomlDocument] with safe field access.
@internal
final class TomlDocumentWrapper {
  /// Creates a [TomlDocumentWrapper].
  const TomlDocumentWrapper(this.logger, this.filePath, this.document);

  /// The logger instance.
  final Logger logger;

  /// The file path of the TOML document.
  final String filePath;

  /// The parsed TOML document.
  final TomlDocument document;

  /// Walks the document following a dot-separated path
  /// (e.g., "toolchain.channel").
  ///
  /// Throws [ZigValidationException] if the path is not found.
  T walk<T>(String path) {
    try {
      dynamic currNode = document.toMap();
      for (final field in path.split('.')) {
        // NOTE: we are traversing this manually, dynamic is a must
        // ignore: avoid_dynamic_calls
        currNode = currNode[field];
      }
      return currNode as T;
    } on Object catch (exception, stackTrace) {
      logger.severe(
        'Failed to find $path in $filePath: $document',
        exception,
        stackTrace,
      );
      throw ZigValidationException([
        '''
Could not find the field `$path` in the TOML file at $filePath.
Please ensure the field exists and is correctly formatted.
The following exception was thrown: $exception''',
      ]);
    }
  }
}

/// Parses zig.toml files containing toolchain configuration.
@internal
interface class ZigTomlParser {
  /// Creates a [ZigTomlParser].
  const ZigTomlParser(this.logger, this.tomlDocumentFactory);

  /// The logger instance.
  final Logger logger;

  /// The TOML document factory.
  final TomlDocumentWrapperFactory tomlDocumentFactory;

  /// Parses a zig.toml file and validates its contents.
  ({String channel, Set<String> targets}) parseToolchainToml(
    String toolchainTomlPath,
  ) {
    logger.info('Looking for zig.toml');
    if (!File(toolchainTomlPath).existsSync()) {
      throw ZigValidationException([
        '''
The zig.toml file was not found at $toolchainTomlPath.
For more information, see https://github.com/kingwill101/native_toolchain_zig''',
      ]);
    }

    logger.info('Parsing zig.toml');
    final TomlDocumentWrapper toolchain;
    try {
      toolchain = tomlDocumentFactory.parseFile(toolchainTomlPath);
    } on Object catch (e, stackTrace) {
      logger.severe('Failed to parse zig.toml', e, stackTrace);
      throw ZigValidationException([
        '''
Failed to parse the zig.toml file at $toolchainTomlPath.
Please check the file for syntax errors.
The following exception was thrown: $e''',
      ]);
    }

    final [
      String channel,
      Set<String> targets,
    ] = ZigValidationException.compose<dynamic>([
      () {
        try {
          return toolchain.walk<String>('toolchain.channel');
        } on ZigValidationException {
          throw const ZigValidationException([
            '''
The zig.toml file must specify the `toolchain.channel` field.
For more information, see https://github.com/kingwill101/native_toolchain_zig''',
          ]);
        }
      },
      () {
        try {
          return toolchain
              .walk<List<dynamic>>('toolchain.targets')
              .cast<String>()
              .toSet();
        } on ZigValidationException {
          throw const ZigValidationException([
            '''
The zig.toml file must specify the `toolchain.targets` field.
For more information, see https://github.com/kingwill101/native_toolchain_zig''',
          ]);
        }
      },
    ]);

    return (channel: channel, targets: targets);
  }
}

/// Parses build.zig.zon (Zig package manifest) files.
@internal
interface class ZigZonParser {
  /// Creates a [ZigZonParser].
  const ZigZonParser(this.logger);

  /// The logger instance.
  final Logger logger;

  /// Parses a build.zig.zon file and extracts package name.
  ///
  /// For now, this is a simple parser that looks for the package name.
  /// In the future, it can be extended to parse more fields.
  ({String packageName}) parseZigZon(String zonPath) {
    logger.info('Looking for build.zig.zon');
    if (!File(zonPath).existsSync()) {
      throw ZigValidationException([
        '''
The build.zig.zon file was not found at $zonPath.
For more information, see https://github.com/kingwill101/native_toolchain_zig''',
      ]);
    }

    logger.info('Parsing build.zig.zon');
    final content = File(zonPath).readAsStringSync();
    // Handles Zig 0.14+ identifier format: .name = .@"pkg-name" or .name = .pkg_name
    // Also handles legacy string format: .name = "pkg-name"
    final nameMatch =
        RegExp(r'\.name\s*=\s*(?:\.@?"([^"]+)"|\.(\w+))')
            .firstMatch(content);

    if (nameMatch == null) {
      throw ZigValidationException([
        '''
Could not find the `.name` field in build.zig.zon at $zonPath.
Please ensure your build.zig.zon file has a `.name = .package_name` field.''',
      ]);
    }

    final packageName = nameMatch.group(1) ?? nameMatch.group(2)!;
    return (packageName: packageName);
  }
}

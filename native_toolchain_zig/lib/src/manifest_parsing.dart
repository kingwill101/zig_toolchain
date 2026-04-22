import 'dart:io';

import 'package:logging/logging.dart';
import 'package:meta/meta.dart';
import 'package:native_toolchain_zig/src/exception.dart';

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
    // Handles Zig 0.14+ identifier format:
    // `.name = .@"pkg-name"` or `.name = .pkg_name`.
    // Also handles legacy string format: .name = "pkg-name"
    final nameMatch = RegExp(
      r'\.name\s*=\s*(?:\.@?"([^"]+)"|\.(\w+))',
    ).firstMatch(content);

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

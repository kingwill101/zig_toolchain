import 'package:meta/meta.dart';
import 'package:native_toolchain_zig/src/manifest_parsing.dart';

/// Validates package-level Zig project metadata needed by the build hook.
@internal
interface class ZigProjectValidator {
  /// Creates a [ZigProjectValidator].
  const ZigProjectValidator({
    required this.zigZonParser,
  });

  /// The parser for build.zig.zon files.
  final ZigZonParser zigZonParser;

  /// Fetches and validates Zig project metadata.
  ///
  /// Returns the Zig package name used to locate the built native library.
  ({String packageName}) fetchAndValidateZigInfo({
    required String zigZonPath,
  }) {
    final (:packageName) = zigZonParser.parseZigZon(zigZonPath);
    return (packageName: packageName);
  }
}

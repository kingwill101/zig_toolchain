import 'package:meta/meta.dart';
import 'package:native_toolchain_zig/src/exception.dart';
import 'package:native_toolchain_zig/src/toml_parsing.dart';

/// Validates Zig project configuration files.
@internal
interface class ZigConfigValidator {
  /// Creates a [ZigConfigValidator].
  const ZigConfigValidator({
    required this.toolchainTomlParser,
    required this.zigZonParser,
  });

  /// The parser for zig.toml files.
  final ZigTomlParser toolchainTomlParser;

  /// The parser for build.zig.zon files.
  final ZigZonParser zigZonParser;

  /// Fetches and validates Zig project configuration.
  ///
  /// Returns the package name and toolchain channel.
  ///
  /// Throws [ZigValidationException] if validation fails.
  ({String packageName, String toolchainChannel}) fetchAndValidateZigInfo({
    required String toolchainTomlPath,
    required String zigZonPath,
    required String targetTriple,
  }) {
    final [
      String packageName,
      String toolchainChannel,
    ] = ZigValidationException.compose<dynamic>([
      () {
        final (:packageName) = zigZonParser.parseZigZon(zigZonPath);
        return packageName;
      },
      () {
        final (:channel, :targets) = toolchainTomlParser.parseToolchainToml(
          toolchainTomlPath,
        );

        final toolchainIssues = <String>[];

        // Zig requires specific version numbers (not unstable channels)
        if (channel.contains('dev') || channel.contains('nightly')) {
          toolchainIssues.add(
            '''
The zig.toml is using the `$channel` channel, which is not allowed.
Please specify an exact version (e.g., `0.14.0`) to ensure a reproducible build.
For more information, see https://github.com/kingwill101/native_toolchain_zig''',
          );
        }

        if (!targets.contains(targetTriple)) {
          toolchainIssues.add(
            '''
The zig.toml does not include the target `$targetTriple`.
If you wish to support this target, please add it to the `targets` array
in the zig.toml file.
For more information, see https://github.com/kingwill101/native_toolchain_zig''',
          );
        }

        if (toolchainIssues.isNotEmpty) {
          throw ZigValidationException(toolchainIssues);
        }

        return channel;
      },
    ]);

    return (packageName: packageName, toolchainChannel: toolchainChannel);
  }
}

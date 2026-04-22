import 'dart:io';

import 'package:meta/meta.dart';
import 'package:native_toolchain_zig/src/exception.dart';
import 'package:path/path.dart' as path;

/// Resolves the Zig project directory from standard locations.
@internal
interface class CrateResolver {
  /// Creates a [CrateResolver].
  const CrateResolver();

  /// Resolves the Zig project directory.
  ///
  /// Searches for directories in [cratePathOptions] relative to [rootPath].
  /// Returns the first existing directory.
  ///
  /// Throws [ZigValidationException] if no directory is found.
  Directory resolveCrateDirectory({
    required String rootPath,
    required List<String> cratePathOptions,
  }) {
    final crateDirectory = cratePathOptions
        .map((option) => path.join(rootPath, option))
        .map(Directory.new)
        .where((dir) => dir.existsSync())
        .firstOrNull;
    if (crateDirectory == null) {
      throw ZigValidationException([
        '''
Could not find the Zig project directory.
The following paths were checked: $cratePathOptions at $rootPath.
Please make sure that the Zig project is in one of these locations, or
explicitly specify the `buildPath` in your `ZigBuilder`.
For more information, see the README at
https://github.com/kingwill101/native_toolchain_zig''',
      ]);
    }
    return crateDirectory;
  }
}

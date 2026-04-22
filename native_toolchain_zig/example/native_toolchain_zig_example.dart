/// Example usage of native_toolchain_zig.
///
/// This example shows how to use [ZigBuilder] in a build hook.
/// Place this code in your `hook/build.dart` file.
library;

import 'package:hooks/hooks.dart';
import 'package:native_toolchain_zig/native_toolchain_zig.dart';

/// Example build hook entry point.
///
/// This is called during the Dart/Flutter build process. It will:
/// 1. Find your Zig project (looks for `zig/`, `native/`, or `src/`)
/// 2. Read your `build.zig.zon` to determine the produced library name
/// 3. Run `zig build` with appropriate cross-compilation settings
/// 4. Link the resulting library with your Dart code
void main(List<String> args) async {
  await build(args, (input, output) async {
    // Simple configuration: only assetName is required
    await const ZigBuilder(
      assetName: 'src/my_ffi_bindings.g.dart',
    ).run(input: input, output: output);

    // Or with more control:
    // await ZigBuilder(
    //   assetName: 'src/my_ffi_bindings.g.dart',
    //   buildMode: BuildMode.debug,  // or .release (default)
    //   buildPath: 'zig',             // or 'native' (auto-detected by default)
    //   extraZigBuildArgs: ['-Dfeature=true'],
    //   extraZigEnvironmentVariables: {'ZIG_CACHE_DIR': '/tmp/zig'},
    // ).run(input: input, output: output);
  });
}

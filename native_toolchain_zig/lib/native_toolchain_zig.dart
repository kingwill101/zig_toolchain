/// Zig support for Dart build hooks.
///
/// This package provides the `ZigBuilder` class for integrating Zig code
/// with Dart projects. It handles cross-platform compilation, dependency
/// management, and native asset bundling automatically.
///
/// Dart build hooks: <https://dart.dev/tools/hooks>
///
/// ## Quick Start
///
/// 1. Install [zigup](https://github.com/zigup/zigup)
/// 2. Add this package: `dart pub add native_toolchain_zig hooks`
/// 3. Create `hook/build.dart`:
///
/// ```dart
/// import 'package:hooks/hooks.dart';
/// import 'package:native_toolchain_zig/native_toolchain_zig.dart';
///
/// void main(List<String> args) async {
///   await build(args, (input, output) async {
///     await ZigBuilder(
///       assetName: 'src/my_bindings.g.dart',
///     ).run(input: input, output: output);
///   });
/// }
/// ```
///
/// 4. Create `zig/zig.toml`:
///
/// ```toml
/// [toolchain]
/// channel = "0.14.0"
/// targets = [
///   "aarch64-linux-gnu",
///   "x86_64-linux-gnu",
///   "aarch64-apple-darwin",
///   "x86_64-apple-darwin",
///   "aarch64-pc-windows-gnu",
///   "x86_64-pc-windows-gnu",
/// ]
/// ```
///
/// See the README for more information and platform-specific setup.
library;

export 'src/exception.dart';
export 'src/zig_builder.dart';

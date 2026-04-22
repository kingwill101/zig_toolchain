/// Build-hook integration for Zig native assets in Dart and Flutter packages.
///
/// This library exposes the package's runtime build API, centered on
/// [ZigBuilder]. Use it from a `hook/build.dart` entrypoint when your package
/// needs to compile a Zig library during a Dart or Flutter build.
///
/// The package expects a conventional Zig project inside your package root,
/// usually under `zig/`, with a `build.zig`, a `build.zig.zon`, and a root
/// source file such as `src/root.zig`. [ZigBuilder] validates that layout,
/// runs `zig build`, discovers the produced native library, and reports it back
/// to Dart's native asset pipeline.
///
/// The primary terms used throughout this package are:
///
/// - "build hook" for the `hook/build.dart` file invoked by Dart's build hook
///   system
/// - "Zig project" for the directory containing `build.zig` and
///   `build.zig.zon`
/// - "native asset" for the built library that Dart or Flutter will load at
///   runtime
///
/// A minimal build hook looks like this:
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
/// In most packages, the only public types you need from this library are:
///
/// - [ZigBuilder] to configure and run `zig build`
/// - [BuildMode] to choose between release and debug output
/// - [ZigBuildException], [ZigValidationException], and
///   [ZigProcessException] when you want to surface failures more precisely
///
/// If you also want generated Dart bindings from Zig source, use the package's
/// CLI or the separate `package:native_toolchain_zig/builder.dart` library for
/// `build_runner` integration. This library itself is focused on the build-hook
/// side.
///
/// See the package README for the supported project layouts, binding
/// generation workflows, and example packages.
library;

import 'package:native_toolchain_zig/src/zig_builder.dart';

export 'src/exception.dart';
export 'src/zig_builder.dart';

/// `build_runner` integration for generating Dart bindings from Zig source.
///
/// Import this library when you want `native_toolchain_zig` to participate in a
/// `build_runner` workflow. The package registers [zigBindingsBuilder] in its
/// `build.yaml`, and `build_runner` invokes it for `*.zig_bindings.yaml`
/// configuration files under `lib/`.
///
/// A typical package setup looks like this:
///
/// ```text
/// lib/src/ffi.zig_bindings.yaml
/// lib/src/ffi.g.dart
/// zig/build.zig
/// zig/src/root.zig
/// ```
///
/// With a config file such as:
///
/// ```yaml
/// zig_dir: zig
/// root_source_file: src/root.zig
/// ```
///
/// Run generation with:
///
/// ```sh
/// dart run build_runner build --delete-conflicting-outputs
/// ```
///
/// Use this library when you already rely on `build_runner` or want generated
/// bindings to participate in the same incremental source-generation workflow
/// as the rest of your package. If you only need Zig native asset compilation,
/// use `package:native_toolchain_zig/native_toolchain_zig.dart` instead.
library;

import 'package:build/build.dart';
import 'package:native_toolchain_zig/src/build_runner_bindings_builder.dart';

/// Creates the `build_runner` builder that generates Dart bindings from Zig.
///
/// `build_runner` calls this factory through the package's `build.yaml`
/// registration. End users normally do not call it directly.
Builder zigBindingsBuilder(BuilderOptions options) {
  return ZigBindingsBuilder(options);
}

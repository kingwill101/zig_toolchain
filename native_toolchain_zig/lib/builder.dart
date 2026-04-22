import 'package:build/build.dart';
import 'package:native_toolchain_zig/src/build_runner_bindings_builder.dart';

/// Factory used by `build_runner` to generate Dart FFI bindings from Zig.
Builder zigBindingsBuilder(BuilderOptions options) {
  return ZigBindingsBuilder(options);
}

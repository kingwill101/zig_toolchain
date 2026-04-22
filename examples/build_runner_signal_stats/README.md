# `build_runner_signal_stats_example`

This example is the dedicated `build_runner` workflow example.

- `lib/src/ffi.zig_bindings.yaml` is the source-generation entrypoint
- `dart run build_runner build --delete-conflicting-outputs` generates
  `lib/src/ffi.g.dart`
- the package still uses `hook/build.dart` for compiling the Zig library

Useful commands:

```sh
dart run build_runner build --delete-conflicting-outputs
dart test
zig build test
```

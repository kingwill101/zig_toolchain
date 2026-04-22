# `c_text_metrics_example`

This example shows the simplest C interop path:

- Zig compiles package-owned C sources from `zig/c/`
- Zig mirrors the C ABI with manual `extern` declarations
- Zig does not need `@cImport` when the package owns that C surface
- `native_toolchain_zig` generates Dart bindings from the Zig surface

Useful commands:

```sh
dart run build_runner build --delete-conflicting-outputs
dart test
zig build test
```

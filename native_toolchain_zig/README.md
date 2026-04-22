# 🧱 `native_toolchain_zig` ⚡

[![Build Status](https://github.com/kingwill101/native_toolchain_zig/actions/workflows/build.yml/badge.svg)](https://github.com/kingwill101/native_toolchain_zig/actions)
[![Pub Version](https://img.shields.io/pub/v/native_toolchain_zig.svg)](https://pub.dev/packages/native_toolchain_zig)
[![MIT License](https://img.shields.io/badge/license-MIT-purple.svg)](https://opensource.org/licenses/MIT)

---

Dart support for Zig native assets and Zig-authored `dart:ffi` bindings.

`native_toolchain_zig` currently covers two related jobs:

- Build a Zig library during Dart or Flutter
  [build hooks](https://dart.dev/tools/hooks) with `ZigBuilder`
- Generate Dart `@Native` bindings directly from exported Zig declarations,
  without relying on Zig's currently-broken C header emission path

The current implementation is intentionally opinionated. It assumes your package
owns both the Zig code and the generated Dart bindings, and it prefers a small,
predictable ABI surface over trying to reflect arbitrary Zig syntax.

## Current Model

For the build-hook side, the package currently expects a conventional Zig
project inside your Dart package, usually under `zig/`.

That Zig project is expected to contain:

- `build.zig`
- `build.zig.zon`
- Your Zig source tree, usually rooted at `src/root.zig`

## Getting Started

1. Install Zig and make `zig` available on your `PATH`
2. If you want Zig version management, use whatever workflow you already trust.
   [zigup](https://github.com/zigup/zigup) is one option, but it is no longer
   required by this package.
3. Add dependencies:
   `dart pub add native_toolchain_zig hooks`
   or `flutter pub add native_toolchain_zig hooks`
4. Create your hook entrypoint and Zig project layout

## Recommended Layout

By default, `native_toolchain_zig` looks for a Zig project in `zig/`, `native/`,
or `src/` under the Dart package root.

```text
my_package/
  hook/
    build.dart
  lib/
    src/
      ffi.g.dart
  zig/
    build.zig
    build.zig.zon
    src/
      root.zig
```

You can override the Zig project directory in `ZigBuilder`, but sticking to
`zig/` keeps the rest of the tooling simpler.

### `hook/build.dart`

```dart
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_zig/native_toolchain_zig.dart';

void main(List<String> args) async {
  await build(args, (input, output) async {
    await ZigBuilder(
      assetName: 'src/ffi.g.dart',
    ).run(input: input, output: output);
  });
}
```

`assetName` is the code-asset name that Dart will load at runtime. In practice
this usually matches the generated bindings file under `lib/src/`.

### Zig Version Management

`native_toolchain_zig` now just invokes `zig` from your environment.

That means version pinning, if you want it, lives outside this package:

- use `zigup`
- use a system-installed Zig
- use CI setup that installs a specific Zig release

The package does not currently require its own toolchain manifest file.

### `build.zig`

Use an ordinary Zig build file that installs a library artifact.

The two important constraints for the current package are:

1. Install the library with `b.installArtifact(...)`
2. Keep the installed library name aligned with `build.zig.zon`'s `.name`,
   because the build-hook side uses `build.zig.zon` to determine the produced
   filename

Example structure:

```zig
const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const lib = b.addLibrary(.{
        .name = "my_package",
        .linkage = .dynamic,
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/root.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });

    b.installArtifact(lib);
}
```

### `build.zig.zon`

The current build-hook integration reads `.name` from `build.zig.zon` and uses
it to locate the installed library file. Keep that `.name` aligned with the
library name from `build.zig`.

Example:

```zig
.{
    .name = .my_package,
    .version = "0.1.0",
    .fingerprint = 0x1234567890abcdef,
    .paths = .{ "build.zig", "build.zig.zon", "src" },
}
```

## Generating FFI Bindings

Zig 0.14 and 0.15 do not currently provide a reliable `-femit-h` path for
exported Zig functions. Because of that, `native_toolchain_zig` now uses a
source-first generator rather than `ffigen`: it parses the Zig root source
tree, follows package-local `@import("...")` edges, validates a constrained
C-ABI-safe surface, and emits Dart bindings directly.

This keeps the binding workflow package-owned and author-time, similar in
spirit to bridge generators such as `flutter-go-bridge`, instead of requiring
each consuming package to maintain a custom `tool/ffigen.dart`.

The package ships the Zig metadata extractor as
`package:native_toolchain_zig/src/zig_api_dump.zig`, and both the CLI and the
optional `build_runner` adapter resolve it through Dart's package config. That
means this works from a normal pub dependency as well; consumers do not need a
copy of `zig_api_dump.zig` in their own package.

Run this from your Dart package root:

```sh
dart run native_toolchain_zig:zig bindings --output lib/src/ffi.g.dart
```

For an auto-regenerating workflow while editing Zig code:

```sh
dart run native_toolchain_zig:zig bindings \
  --output lib/src/ffi.g.dart \
  --watch
```

If the generator cannot infer your Zig root source file from `build.zig`, pass
it explicitly:

```sh
dart run native_toolchain_zig:zig bindings \
  --output lib/src/ffi.g.dart \
  --root-source-file src/root.zig
```

What the command does:

1. Auto-discovers your Zig project in `zig/`, `native/`, or `src/`
2. Resolves the Zig root source file from `build.zig` or common defaults such
   as `src/root.zig`
3. Uses Zig's own parser to extract the exported ABI surface from the root file,
   nested named containers, and imported Zig modules
4. Generates Dart `@Native` bindings directly from that metadata
5. Preserves named Zig enums as generated Dart enums instead of lowering them
   to raw integers

The `build_runner` path described below uses the same generator core. The only
difference is how regeneration gets triggered.

By default the generated bindings include `@ffi.DefaultAsset(...)`, and the
asset ID is inferred from your package name plus the `--output` path under
`lib/`. If you write bindings somewhere else, pass `--asset-id` explicitly.

### Optional: `build_runner`

If your package already uses `build_runner`, or you want bindings generation to
fit into the rest of your source-generation workflow, `native_toolchain_zig`
also ships a builder.

Add `build_runner` as a dev dependency:

```sh
dart pub add --dev build_runner
```

Create a config file under `lib/`, for example
`lib/src/ffi.zig_bindings.yaml`:

```yaml
# All fields are optional if your package uses zig/ and build.zig already
# points at the root source file.
zig_dir: zig
root_source_file: src/root.zig

# Optional override for @DefaultAsset(...) in the generated Dart file.
# asset_id: package:my_package/src/ffi.g.dart
```

Then run:

```sh
dart run build_runner build --delete-conflicting-outputs
```

For watch mode:

```sh
dart run build_runner watch --delete-conflicting-outputs
```

Each `*.zig_bindings.yaml` file generates a sibling `*.g.dart` file. For
example:

```text
lib/src/ffi.zig_bindings.yaml -> lib/src/ffi.g.dart
```

The builder reads the reachable Zig source files as dependencies, so changing a
package-local imported Zig module will invalidate and regenerate the Dart
bindings automatically.

Use the CLI if you want the lightest setup or a package-local watcher with no
`build_runner` dependency. Use `build_runner` if you already have that workflow
and want bindings generation folded into it.

## Examples

If you want a concrete starting point, copy the example that matches your
package shape:

- `examples/dart_only`
  Pure Zig with no C dependency. The ABI stays in `zig/src/root.zig`, while the
  implementation lives in helper modules. This is the smallest "just Zig +
  Dart" example and a good default starting point.
- `examples/namespaced_layout`
  Multi-file Zig layout where the ABI lives in imported, namespaced containers
  such as `api.abi.*`. This is the example to copy if you want a larger Zig
  package structure with comments, nested declarations, and imported namespaces.
- `examples/build_runner_signal_stats`
  Dedicated `build_runner` example. It keeps generator inputs explicit in
  `lib/src/ffi.zig_bindings.yaml`, uses `build_runner` for `ffi.g.dart`, and
  still uses `hook/build.dart` for compiling the Zig library.
- `examples/c_text_metrics`
  Zig compiling package-owned C code from `zig/c/` directly. It mirrors the C
  ABI with manual Zig `extern` declarations and does not rely on `@cImport`.
  Copy this if your package owns the C surface and you just want Zig to compile
  it.
- `examples/cjson_probe`
  Zig wrapping a vendored third-party C library through `@cImport` while still
  exporting a package-owned Zig ABI for Dart. Copy this if you need to vendor
  upstream C code and keep the Dart-facing surface stable.
- `examples/image_probe`
  Semi-serious Zig + Dart package that probes PNG, JPEG, GIF, and WebP headers
  without fully decoding the image. It includes generated bindings,
  `ffi.zig_bindings.yaml`, Zig unit tests, and Dart integration tests, and is a
  better reference than the toy examples when you want a realistic package.
- `examples/flutter_image_probe_app`
  Flutter app consuming `image_probe_example`. Use this to verify that a
  Zig-backed package builds and runs inside Flutter, including Android builds.

In practice:

- Start with `examples/dart_only` if you are building a new pure-Zig package.
- Start with `examples/namespaced_layout` if your Zig codebase is already
  split across modules and namespaces.
- Start with `examples/build_runner_signal_stats` if you want generation
  managed by `build_runner`.
- Start with `examples/c_text_metrics` or `examples/cjson_probe` depending on
  whether the C surface is package-owned or vendored from upstream.

### Supported Zig Surface

The source-first generator intentionally supports a constrained ABI surface.
That is a feature, not a bug: it gives predictable generated Dart without
depending on Zig's currently-broken header emission.

Today that surface includes:

- `export fn`
- Exported globals, as long as the declaration has an explicit type annotation
- Named `const Name = extern struct { ... }`
- Named `const Name = extern union { ... }`
- Named `const Name = enum(c_int) { ... }` or another explicit integer tag type
- Declarations reachable from the configured root source file through
  package-local `@import("...")`
- Declarations inside named containers and namespaces, not just top-level items
- Copied documentation/comments for library headers, types, fields, enum tags,
  globals, functions, and documented parameters
- Enum parameters, returns, fields, and globals emitted as typed Dart enums
  instead of raw integers

Supported type references in signatures and fields currently include:

- Primitive ABI types such as `bool`, `i8`, `i16`, `i32`, `i64`, `u8`, `u16`,
  `u32`, `u64`, `isize`, `usize`, `f32`, `f64`, `void`, `anyopaque`, and the
  common `c_*` integer and float spellings
- Named ABI containers that are part of the reachable exported surface
- Pointers of the forms `*T`, `*const T`, `[*]T`, `[*:sentinel]T`,
  `[*c]T`, and their `const` variants

Pointer qualifiers such as `const` and sentinel information are preserved when
parsing Zig, but all of these lower to `ffi.Pointer<...>` on the Dart side.

For example, namespaced exports from imported files work:

```zig
const api = @import("api.zig");

comptime {
    _ = api;
}
```

```zig
// api.zig
pub const abi = struct {
    pub const Color = enum(c_int) {
        red = 1,
        green = 2,
    };

    pub const Point = extern struct {
        x: f32,
        y: f32,
        color: Color,
    };
};

pub const exports = struct {
    export fn make_point(x: f32, y: f32, color: abi.Color) abi.Point {
        return .{ .x = x, .y = y, .color = color };
    }
};
```

Simple top-level exports also work:

```zig
const Point = extern struct {
    x: f32,
    y: f32,
};

const Color = enum(c_int) {
    red = 1,
    green = 2,
};

export var zig_counter: usize = 0;

export fn favorite_color() Color {
    return .green;
}

export fn make_point(x: f32, y: f32) Point {
    return .{ .x = x, .y = y };
}
```

Current limitations that are still intentional:

- Function-local declarations inside bodies are not discovered
- Anonymous inline container types in ABI signatures are not supported; use a
  named `const` declaration instead
- Non-`extern` structs and unions are rejected for the exported ABI surface
- Enums must have an explicit integer tag type
- Tuple-like struct fields are rejected
- Arrays, slices, optionals, error unions, and other richer Zig type forms are
  not part of the supported Dart generator surface yet

Do **not** use `extern enum`; current Zig rejects that syntax. Use
`enum(c_int)`, `enum(u8)`, or another explicit tag type instead.

## Features

- ✅ Dart and Flutter build-hook integration for Zig native assets
- ✅ Source-first Dart FFI generation from exported Zig declarations
- ✅ Multi-file ABI discovery through package-local Zig imports
- ✅ Typed Dart enum generation instead of flattening enums to raw integers
- ✅ Zig comment and doc-comment propagation into generated Dart
- ✅ Optional `build_runner` integration for bindings generation
- ✅ Dependency tracking for both native builds and generated bindings

## Platform Notes

### Android

For Android builds, ensure you have the Android NDK installed. The build will
automatically configure the necessary environment variables for cross-compilation.

### iOS

iOS builds require Xcode command-line tools. The build will automatically handle
simulator vs. device target configuration.

### Linux & Windows

These platforms require the appropriate GNU toolchain (gcc/g++) installed.

## Troubleshooting

**Error: Could not find the crate directory**

Ensure your Zig project is in one of these locations:
- `zig/` (preferred)
- `native/`
- `src/`

Or explicitly specify the path in `ZigBuilder`:

```dart
ZigBuilder(
  assetName: 'src/bindings.g.dart',
  buildPath: 'path/to/zig',
)
```

**Error: Could not find the `.name` field in `build.zig.zon`**

Check that your `build.zig.zon` includes a package name, for example:

```zig
.{
    .name = .my_package,
    .version = "0.1.0",
}
```

**Error: `zig` could not be executed**

Ensure `zig` is installed and available on your `PATH`. If you manage Zig with
`zigup`, make sure the shim is installed correctly in the environment that runs
the Dart or Flutter build.

## License

This project is licensed under the MIT License - see the LICENSE file for
details.

## Related Projects

- [native_toolchain_rust](https://github.com/GregoryConrad/native_toolchain_rust) -
  Rust support for Dart (inspiration for this project)
- [hooks](https://pub.dev/packages/hooks) - Dart build hooks infrastructure

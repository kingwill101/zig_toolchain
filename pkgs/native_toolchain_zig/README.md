# 🧱 `native_toolchain_zig` ⚡

[![Build Status](https://github.com/kingwill101/native_toolchain_zig/actions/workflows/build.yml/badge.svg)](https://github.com/kingwill101/native_toolchain_zig/actions)
[![Pub Version](https://img.shields.io/pub/v/native_toolchain_zig.svg)](https://pub.dev/packages/native_toolchain_zig)
[![MIT License](https://img.shields.io/badge/license-MIT-purple.svg)](https://opensource.org/licenses/MIT)

---

Zig support for Dart's [build hooks](https://dart.dev/tools/hooks).

## Why native_toolchain_zig?

1. **It's opinionated.**
   That might sound bad, but it's opinionated in the way that _keeps you from
   shooting yourself in the foot_.
2. **Does more with less.**
   The API is incredibly easy to use: the only thing you _need_ to provide is
   `assetName`, and the rest is auto-magically figured out.
   (But you can still tweak the functionality as much as you need to!)

## Getting Started

1. Install [zigup](https://github.com/zigup/zigup) for Zig on your development
   computer (if you are a library author, consumers of your package will have
   to do the same)
2. Run `flutter pub add native_toolchain_zig hooks` for Flutter or
   `dart pub add native_toolchain_zig hooks` for Dart-only
3. See [Code Setup](#code-setup)

## Code Setup

`native_toolchain_zig` will look (by default) for `zig/`, `native/`, or `src/`
(customizable) in your Dart package's root.

If you haven't already, create a `build.zig` and `zig.toml` in your chosen Zig
directory; keep reading for what these files must contain (but don't worry if
you forget, you'll get a helpful error message).

### `hook/build.dart`

```dart
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_zig/native_toolchain_zig.dart';

void main(List<String> args) async {
  await build(args, (input, output) async {
    await ZigBuilder(
      assetName: 'src/my_ffi_bindings.g.dart',
      // ...maybe enable some Zig build options in here too
    ).run(input: input, output: output);
  });
}
```

### `zig.toml`

Keep at least the following in your `zig.toml`.

```toml
[toolchain]
channel = "0.14.0"  # or newer; must be a specific version

# The targets you want to support; these are the default:
targets = [
  # Android
  "aarch64-linux-android",
  "arm-linux-android",
  "x86_64-linux-android",

  # iOS (device + simulator)
  "aarch64-macos",
  "aarch64-macos-sim",
  "x86_64-macos-sim",

  # Windows
  "aarch64-windows-gnu",
  "x86_64-windows-gnu",

  # Linux
  "aarch64-linux-gnu",
  "x86_64-linux-gnu",

  # macOS
  "aarch64-macos",
  "x86_64-macos",
]
```

### `build.zig`

Create a `build.zig` file with a standard Zig build configuration. At minimum,
your build should:

1. Define a library target that produces a native asset
2. Accept configuration for the target OS and architecture
3. Link against any required system libraries

Example structure:

```zig
const std = @import("std");

pub fn build(b: *std.Build) void {
    const optimize = b.standardOptimizeOption(.{});
    const target = b.standardTargetOptions(.{});

    const lib = b.addSharedLibrary(.{
        .name = "my_lib",
        .root_source_file = b.path("src/lib.zig"),
        .target = target,
        .optimize = optimize,
    });

    b.installArtifact(lib);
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

By default the generated bindings include `@ffi.DefaultAsset(...)`, and the
asset ID is inferred from your package name plus the `--output` path under
`lib/`. If you write bindings somewhere else, pass `--asset-id` explicitly.

See the examples directory for both styles:

- `examples/dart_only_example` keeps the ABI surface in `root.zig` and pushes
  implementation into helper modules
- `examples/namespaced_layout_example` keeps the ABI in imported, namespaced
  containers so consumers can copy a larger multi-file layout directly

### Supported Zig Surface

The source-first generator intentionally supports a constrained ABI surface.
That is a feature, not a bug: it gives predictable generated Dart without
depending on Zig's currently-broken header emission.

Exported functions and globals can live at top level or inside named containers
that are reachable from the configured root source file, including declarations
found through package-local `@import("...")`. Function-local declarations are
not discovered yet.

That is intentional. Function-local ABI declarations are a poor fit for stable
binding generation:

- a type declared inside a function body cannot be referenced from that
  function's exported signature
- a function-local `export fn` only emits if the enclosing code is actually
  analyzed and codegenerated, which makes symbol discovery reachability-dependent

For example:

```zig
const api = @import("api.zig");

comptime {
    _ = api;
}
```

```zig
// api.zig
pub const abi = struct {
    pub const Point = extern struct {
        x: f32,
        y: f32,
    };
};

pub const exports = struct {
    export fn make_point(x: f32, y: f32) abi.Point {
        return .{ .x = x, .y = y };
    }
};
```

Simple top-level exports also work:

```zig
export fn zig_add(a: i32, b: i32) i32 {
    return a + b;
}

export var zig_counter: i32 = 0;
```

Use `extern struct` and `extern union` for by-value compound types:

```zig
const Point = extern struct {
    x: f32,
    y: f32,
};
```

For enums, use an explicit integer tag type:

```zig
const Color = enum(c_int) {
    red = 1,
    green = 2,
    blue = 3,
};
```

Do **not** use `extern enum`; current Zig rejects that syntax. Use
`enum(c_int)`, `enum(u8)`, or another explicit tag type instead.

The generated Dart now preserves direct enum parameters and return values as
typed Dart enums. For example, exported Zig like this:

```zig
export fn favorite_color() Color {
    return .green;
}

export fn next_color(color: Color) Color {
    return switch (color) {
        .red => .green,
        .green => .blue,
        .blue => .red,
    };
}
```

produces a Dart enum plus typed bindings rather than raw `int` wrappers.

## Features

- ✅ Multi-platform support (Android, iOS, Windows, Linux, macOS)
- ✅ Static and dynamic linking modes
- ✅ Automatic Zig toolchain management via zigup
- ✅ Smart platform-specific build configuration
- ✅ Helpful error messages and validation
- ✅ Incremental builds with dependency tracking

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

**Error: Failed to parse zig.toml**

Check that your `zig.toml` is valid TOML and includes the required `[toolchain]`
section with `channel` and `targets` fields.

## License

This project is licensed under the MIT License - see the LICENSE file for
details.

## Related Projects

- [native_toolchain_rust](https://github.com/GregoryConrad/native_toolchain_rust) -
  Rust support for Dart (inspiration for this project)
- [hooks](https://pub.dev/packages/hooks) - Dart build hooks infrastructure

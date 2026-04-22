import 'package:dart_only_example/src/ffi.g.dart';

export 'package:dart_only_example/src/ffi.g.dart';

/// Dart-side wrapper for the Zig `Color` enum.
///
/// Zig exposes this as `enum(c_int)`, but current emitted C lowers exported
/// enum parameters and return values to plain integers, so `ffigen` generates
/// `int` bindings rather than a Dart enum.
enum ColorValue {
  red(1),
  green(2),
  blue(3);

  const ColorValue(this.value);

  final int value;

  static ColorValue fromValue(int value) => switch (value) {
    1 => red,
    2 => green,
    3 => blue,
    _ => throw ArgumentError.value(
      value,
      'value',
      'Unknown Zig Color enum value',
    ),
  };
}

ColorValue favoriteColor() => ColorValue.fromValue(favorite_color());

ColorValue nextColor(ColorValue color) =>
    ColorValue.fromValue(next_color(color.value));

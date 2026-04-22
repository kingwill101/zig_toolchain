import 'dart:ffi' as ffi;

import 'package:dart_only_example/dart_only_example.dart';
import 'package:test/test.dart';

void main() {
  test('zig_add correctly adds', () {
    expect(zig_add(1, 1), equals(2));
    expect(zig_add(3, 4), equals(7));
    expect(zig_add(-1, 1), equals(0));
  });

  test('struct round-trips work', () {
    final point = make_point(1.5, -2.25);
    expect(point.x, closeTo(1.5, 0.0001));
    expect(point.y, closeTo(-2.25, 0.0001));

    final translated = translate_point(point, 2.0, 0.25);
    expect(translated.x, closeTo(3.5, 0.0001));
    expect(translated.y, closeTo(-2.0, 0.0001));
  });

  test('union values are readable', () {
    final intValue = make_int_value(42);
    expect(intValue.as_int, equals(42));

    final floatValue = make_float_value(3.5);
    expect(floatValue.as_float, closeTo(3.5, 0.0001));
  });

  test('pointer plus length structs are supported', () {
    final window = make_byte_window(ffi.nullptr, 0);
    expect(window.data.address, equals(0));
    expect(window.len, equals(0));
  });

  test('globals and void functions are accessible', () {
    reset_counter();
    expect(zig_counter, equals(0));
    expect(increment_counter(5), equals(5));
    expect(zig_counter, equals(5));

    zig_counter = 12;
    expect(increment_counter(3), equals(15));
    expect(zig_counter, equals(15));
  });

  test('c style enums currently lower to integers in raw bindings', () {
    expect(favorite_color(), equals(2));
  });

  test('enum wrappers convert raw integer bindings back to Dart enums', () {
    expect(favoriteColor(), equals(ColorValue.green));
    expect(nextColor(ColorValue.red), equals(ColorValue.green));
    expect(nextColor(ColorValue.green), equals(ColorValue.blue));
    expect(nextColor(ColorValue.blue), equals(ColorValue.red));
  });
}

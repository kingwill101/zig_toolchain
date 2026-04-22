import 'dart:ffi' as ffi;

import 'package:ffi/ffi.dart';
import 'package:namespaced_layout_example/namespaced_layout_example.dart';
import 'package:test/test.dart';

void main() {
  test('enum globals and wrappers work from namespaced imports', () {
    active_mode = api_abi_Mode.safe;
    expect(current_mode(), equals(api_abi_Mode.safe));
    expect(next_mode(api_abi_Mode.fast), equals(api_abi_Mode.balanced));
    expect(next_mode(api_abi_Mode.balanced), equals(api_abi_Mode.safe));
    expect(next_mode(api_abi_Mode.safe), equals(api_abi_Mode.fast));
  });

  test('structs with enum fields are generated from imported modules', () {
    final pixel = make_pixel(10, -2, api_abi_Color.red);
    expect(pixel.x, equals(10));
    expect(pixel.y, equals(-2));
    expect(pixel.color, equals(api_abi_Color.red));

    final shifted = shift_pixel(pixel, 4, 7);
    expect(shifted.x, equals(14));
    expect(shifted.y, equals(5));
    expect(shifted.color, equals(api_abi_Color.red));

    final cycled = cycle_pixel_color(shifted);
    expect(cycled.color, equals(api_abi_Color.green));
  });

  test('pointer-length structs and nested enums round-trip', () {
    final bytes = 'Namespaced'.toNativeUtf8();
    addTearDown(() => calloc.free(bytes));

    final view = view_bytes(bytes.cast<ffi.Uint8>(), 10);
    expect(view.data.address, equals(bytes.address));
    expect(view.len, equals(10));
    expect(view.ascii, isTrue);

    final stats = capture_stats(12, true, api_abi_Mode.balanced, view);
    expect(stats.mode, equals(api_abi_Mode.balanced));
    expect(stats.ticks, equals(12));
    expect(stats.ok, isTrue);
    expect(stats.last_len, equals(10));
  });
}

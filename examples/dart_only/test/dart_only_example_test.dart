import 'dart:ffi' as ffi;

import 'package:dart_only_example/dart_only_example.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

void main() {
  test('zig_add correctly adds', () {
    expect(zig_add(1, 1), equals(2));
    expect(zig_add(3, 4), equals(7));
    expect(zig_add(-1, 1), equals(0));
  });

  test('struct round-trips work across helper modules', () {
    final point = make_point(1.5, -2.25);
    expect(point.x, closeTo(1.5, 0.0001));
    expect(point.y, closeTo(-2.25, 0.0001));

    final translated = translate_point(point, 2.0, 0.25);
    expect(translated.x, closeTo(3.5, 0.0001));
    expect(translated.y, closeTo(-2.0, 0.0001));

    final rect = make_rectangle(point, 4.0, 3.0, true);
    expect(rect.highlighted, isTrue);
    expect(rectangle_area(rect), closeTo(12.0, 0.0001));
    expect(rectangle_contains(rect, translated), isTrue);
    expect(rectangle_contains(rect, make_point(8.0, 8.0)), isFalse);
  });

  test('union values are readable', () {
    final intValue = make_int_value(42);
    expect(intValue.as_int, equals(42));

    final floatValue = make_float_value(3.5);
    expect(floatValue.as_float, closeTo(3.5, 0.0001));

    final largeValue = make_large_value(1 << 40);
    expect(largeValue.as_u64, equals(1 << 40));
  });

  test('pointer plus length structs are supported', () {
    final bytes = 'hello'.toNativeUtf8();
    addTearDown(() => calloc.free(bytes));

    final window = make_byte_window(bytes.cast<ffi.Uint8>(), 5);
    expect(window.data.address, equals(bytes.address));
    expect(window.len, equals(5));
    expect(window.is_ascii, isTrue);
  });

  test('globals and void functions are accessible', () {
    reset_counter();
    expect(zig_counter, equals(0));
    expect(increment_counter(5), equals(5));
    expect(zig_counter, equals(5));

    expect(increment_counter(-2), equals(3));
    expect(zig_counter, equals(3));
  });

  test('enum values, enum globals, and enum struct fields are generated', () {
    current_color = Color.amber;
    expect(favorite_color(), equals(Color.amber));
    expect(cycle_current_color(), equals(Color.red));
    expect(current_color, equals(Color.red));

    expect(next_color(Color.red), equals(Color.green));
    expect(next_color(Color.green), equals(Color.blue));
    expect(next_color(Color.blue), equals(Color.amber));
    expect(next_color(Color.amber), equals(Color.red));

    expect(classify_temperature(-12), equals(TemperatureBand.freezing));
    expect(classify_temperature(12), equals(TemperatureBand.warm));
    expect(classify_temperature(35), equals(TemperatureBand.hot));

    final paletteEntry = build_palette(Color.blue, true, 8);
    expect(paletteEntry.primary, equals(Color.blue));
    expect(paletteEntry.accent, equals(Color.green));
    expect(paletteEntry.band, equals(TemperatureBand.cold));
    expect(paletteEntry.visible, isTrue);

    final repainted = repaint_palette(paletteEntry, Color.amber);
    expect(repainted.primary, equals(Color.amber));
    expect(repainted.accent, equals(Color.red));
    expect(repainted.band, equals(TemperatureBand.cold));
  });

  test('string pointers and nested structs carry metadata', () {
    final name = 'Milo'.toNativeUtf8();
    addTearDown(() => calloc.free(name));

    final person = create_person(
      name.cast<ffi.Uint8>(),
      41,
      12,
      90210,
      Color.blue,
    );
    expect(person.age, equals(41));
    expect(person.name.address, equals(name.address));
    expect(person.name_len, equals(4));
    expect(person.address.house_number, equals(12));
    expect(person.address.zip_code, equals(90210));
    expect(person.favorite_color, equals(Color.blue));
    expect(is_ascii_person_name(person), isTrue);

    final older = celebrate_birthday(person);
    expect(older.age, equals(42));
    expect(older.favorite_color, equals(Color.blue));
  });

  test('snapshots combine globals, structs, and enums', () {
    final bytes = 'status'.toNativeUtf8();
    addTearDown(() => calloc.free(bytes));

    reset_counter();
    current_color = Color.green;
    increment_counter(5);
    increment_counter(-2);
    classify_temperature(22);

    final snapshot = snapshot_stats(
      make_byte_window(bytes.cast<ffi.Uint8>(), 6),
    );
    expect(snapshot.current_count, equals(3));
    expect(snapshot.high_water_mark, equals(5));
    expect(snapshot.active_color, equals(Color.green));
    expect(snapshot.last_band, equals(TemperatureBand.warm));
    expect(snapshot.has_bytes, isTrue);
    expect(snapshot.last_window_len, equals(6));
  });
}

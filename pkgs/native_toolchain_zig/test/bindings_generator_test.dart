import 'dart:io';

import 'package:native_toolchain_zig/src/bindings_generator.dart';
import 'package:path/path.dart' as path;
import 'package:test/test.dart';

void main() {
  test('generateBindings emits typed enums from Zig source', () async {
    final tempDirectory = await Directory.systemTemp.createTemp(
      'native_toolchain_zig_bindings_test_',
    );
    addTearDown(() async {
      if (tempDirectory.existsSync()) {
        await tempDirectory.delete(recursive: true);
      }
    });

    await File(
      path.join(tempDirectory.path, 'pubspec.yaml'),
    ).writeAsString('name: binding_test_package\n');
    await Directory(
      path.join(tempDirectory.path, 'zig', 'src'),
    ).create(recursive: true);
    await File(
      path.join(tempDirectory.path, 'zig', 'src', 'root.zig'),
    ).writeAsString(r'''
const Color = enum(c_int) {
    red = 1,
    green = 2,
    blue = 3,
};

const Point = extern struct {
    x: f32,
    y: f32,
};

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

export fn make_point(x: f32, y: f32) Point {
    return Point{
        .x = x,
        .y = y,
    };
}
''');

    await generateBindings(
      ZigBindingsOptions(
        packageRoot: tempDirectory.path,
        output: 'lib/src/ffi.g.dart',
      ),
    );

    final generated = await File(
      path.join(tempDirectory.path, 'lib', 'src', 'ffi.g.dart'),
    ).readAsString();

    expect(generated, contains('enum Color {'));
    expect(generated, contains('red(1),'));
    expect(generated, contains('green(2),'));
    expect(
      generated,
      contains("@ffi.Native<ffi.Int Function()>(symbol: 'favorite_color')"),
    );
    expect(generated, contains('external int _favorite_colorRaw();'));
    expect(
      generated,
      contains('Color favorite_color() => '),
    );
    expect(
      generated,
      contains('Color.fromValue(_favorite_colorRaw());'),
    );
    expect(generated, contains('final class Point extends ffi.Struct {'));
  });
}

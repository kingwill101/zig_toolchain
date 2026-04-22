import 'package:native_toolchain_zig/src/zig_builder.dart';
import 'package:test/test.dart';

void main() {
  group('BuildMode', () {
    test('has release variant', () {
      expect(BuildMode.release, isNotNull);
      expect(BuildMode.release.name, equals('release'));
    });

    test('has debug variant', () {
      expect(BuildMode.debug, isNotNull);
      expect(BuildMode.debug.name, equals('debug'));
    });

    test('can be used in switch expressions', () {
      final result = switch (BuildMode.release) {
        BuildMode.release => 'optimized',
        BuildMode.debug => 'debuggable',
      };

      expect(result, equals('optimized'));
    });
  });
}

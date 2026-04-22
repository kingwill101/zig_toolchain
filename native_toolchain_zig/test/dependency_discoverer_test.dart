import 'dart:io';

import 'package:native_toolchain_zig/src/dependency_discoverer.dart';
import 'package:path/path.dart' as path;
import 'package:test/test.dart';

void main() {
  group('DependencyDiscoverer', () {
    late Directory tempDir;
    late DependencyDiscoverer discoverer;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync();
      discoverer = const DependencyDiscoverer();
    });

    tearDown(() {
      tempDir.deleteSync(recursive: true);
    });

    test('returns empty list for non-existent file', () {
      final nonExistent = path.join(tempDir.path, 'nonexistent.d');
      final deps = discoverer.discover(nonExistent);

      expect(deps, isEmpty);
    });

    test('parses simple dependency file', () {
      final depFile = File(path.join(tempDir.path, 'build.d'));
      depFile.writeAsStringSync('target: dep1.o dep2.o dep3.o');

      final deps = discoverer.discover(depFile.path);

      expect(deps, containsAll(['dep1.o', 'dep2.o', 'dep3.o']));
    });

    test('handles dependencies with paths', () {
      final depFile = File(path.join(tempDir.path, 'build.d'));
      depFile.writeAsStringSync(
        'build/output: src/lib.zig src/utils.zig deps/external.zig',
      );

      final deps = discoverer.discover(depFile.path);

      expect(deps, containsAll(['src/lib.zig', 'src/utils.zig']));
    });

    test('ignores empty whitespace', () {
      final depFile = File(path.join(tempDir.path, 'build.d'));
      depFile.writeAsStringSync('target:   dep1.o    dep2.o   ');

      final deps = discoverer.discover(depFile.path);

      expect(deps, equals(['dep1.o', 'dep2.o']));
    });

    test('returns empty for malformed file', () {
      final depFile = File(path.join(tempDir.path, 'build.d'));
      depFile.writeAsStringSync('malformed content without colon');

      final deps = discoverer.discover(depFile.path);

      expect(deps, isEmpty);
    });
  });
}

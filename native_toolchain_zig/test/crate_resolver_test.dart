import 'dart:io';

import 'package:native_toolchain_zig/native_toolchain_zig.dart';
import 'package:native_toolchain_zig/src/crate_resolver.dart';
import 'package:path/path.dart' as path;
import 'package:test/test.dart';

void main() {
  group('CrateResolver', () {
    late Directory tempDir;
    late CrateResolver resolver;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync();
      resolver = const CrateResolver();
    });

    tearDown(() {
      tempDir.deleteSync(recursive: true);
    });

    test('finds directory in first option', () {
      Directory(path.join(tempDir.path, 'zig')).createSync();

      final result = resolver.resolveCrateDirectory(
        rootPath: tempDir.path,
        cratePathOptions: ['zig', 'native', 'src'],
      );

      expect(result.path, endsWith('zig'));
    });

    test('finds directory in fallback option', () {
      Directory(path.join(tempDir.path, 'native')).createSync();

      final result = resolver.resolveCrateDirectory(
        rootPath: tempDir.path,
        cratePathOptions: ['zig', 'native', 'src'],
      );

      expect(result.path, endsWith('native'));
    });

    test('throws when no directory found', () {
      expect(
        () => resolver.resolveCrateDirectory(
          rootPath: tempDir.path,
          cratePathOptions: ['zig', 'native', 'src'],
        ),
        throwsA(isA<ZigValidationException>()),
      );
    });

    test('prefers first matching directory', () {
      Directory(path.join(tempDir.path, 'zig')).createSync();
      Directory(path.join(tempDir.path, 'native')).createSync();

      final result = resolver.resolveCrateDirectory(
        rootPath: tempDir.path,
        cratePathOptions: ['zig', 'native'],
      );

      expect(result.path, endsWith('zig'));
    });

    test('error message includes checked paths', () {
      try {
        resolver.resolveCrateDirectory(
          rootPath: tempDir.path,
          cratePathOptions: ['zig', 'native'],
        );
        fail('Should have thrown');
      } on ZigValidationException catch (e) {
        expect(e.errors[0], contains('zig'));
        expect(e.errors[0], contains('native'));
      }
    });
  });
}

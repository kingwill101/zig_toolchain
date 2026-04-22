import 'dart:io';

import 'package:logging/logging.dart';
import 'package:native_toolchain_zig/native_toolchain_zig.dart';
import 'package:native_toolchain_zig/src/manifest_parsing.dart';
import 'package:test/test.dart';

void main() {
  group('ZigZonParser', () {
    late Directory tempDir;
    late ZigZonParser parser;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync();
      parser = ZigZonParser(Logger.detached('test'));
    });

    tearDown(() {
      tempDir.deleteSync(recursive: true);
    });

    test('parses identifier package names', () {
      final zonFile = File('${tempDir.path}/build.zig.zon')
        ..writeAsStringSync('''
.{
    .name = .my_package,
    .version = "0.1.0",
}
''');

      final result = parser.parseZigZon(zonFile.path);

      expect(result.packageName, equals('my_package'));
    });

    test('parses quoted identifier package names', () {
      final zonFile = File('${tempDir.path}/build.zig.zon')
        ..writeAsStringSync('''
.{
    .name = .@"my-package",
    .version = "0.1.0",
}
''');

      final result = parser.parseZigZon(zonFile.path);

      expect(result.packageName, equals('my-package'));
    });

    test('throws when build.zig.zon is missing', () {
      expect(
        () => parser.parseZigZon('${tempDir.path}/missing.zon'),
        throwsA(isA<ZigValidationException>()),
      );
    });

    test('throws when build.zig.zon has no name', () {
      final zonFile = File('${tempDir.path}/build.zig.zon')
        ..writeAsStringSync('''
.{
    .version = "0.1.0",
}
''');

      expect(
        () => parser.parseZigZon(zonFile.path),
        throwsA(isA<ZigValidationException>()),
      );
    });
  });
}

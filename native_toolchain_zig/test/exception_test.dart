import 'dart:io' show ProcessException;

import 'package:native_toolchain_zig/native_toolchain_zig.dart';
import 'package:test/test.dart';

void main() {
  group('ZigValidationException', () {
    test('can be created with errors', () {
      const errors = ['Error 1', 'Error 2'];
      const exception = ZigValidationException(errors);

      expect(exception.errors, equals(errors));
    });

    test('toString includes all errors', () {
      const errors = ['First error', 'Second error'];
      const exception = ZigValidationException(errors);
      final string = exception.toString();

      expect(string, contains('First error'));
      expect(string, contains('Second error'));
    });

    test('compose collects errors from all operations', () {
      expect(
        () {
          ZigValidationException.compose<String>([
            () => throw const ZigValidationException(['Error A']),
            () => throw const ZigValidationException(['Error B']),
          ]);
        },
        throwsA(
          isA<ZigValidationException>().having(
            (e) => e.errors.length,
            'error count',
            equals(2),
          ),
        ),
      );
    });

    test('compose returns results if no errors', () {
      final results = ZigValidationException.compose<String>([
        () => 'Result 1',
        () => 'Result 2',
      ]);

      expect(results, equals(['Result 1', 'Result 2']));
    });
  });

  group('ZigProcessException', () {
    test('can be created with message', () {
      const exception = ZigProcessException('Test error');

      expect(exception.message, equals('Test error'));
      expect(exception.inner, isNull);
    });

    test('toString includes message', () {
      const exception = ZigProcessException('Failed to run zig');
      final string = exception.toString();

      expect(string, contains('Failed to run zig'));
    });

    test('can include inner ProcessException', () {
      const exception = ZigProcessException(
        'Outer error',
        inner: ProcessException('zig', []),
      );

      expect(exception.inner, isNotNull);
    });
  });

  group('Exception hierarchy', () {
    test('ZigValidationException is a ZigBuildException', () {
      const exception = ZigValidationException(['error']);
      expect(exception, isA<ZigBuildException>());
    });

    test('ZigProcessException is a ZigBuildException', () {
      const exception = ZigProcessException('error');
      expect(exception, isA<ZigBuildException>());
    });
  });
}

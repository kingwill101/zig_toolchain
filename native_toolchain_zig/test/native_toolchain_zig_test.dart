import 'package:native_toolchain_zig/native_toolchain_zig.dart';
import 'package:test/test.dart';

void main() {
  group('ZigBuilder', () {
    test('can be instantiated', () {
      const builder = ZigBuilder(
        assetName: 'test/bindings.dart',
      );
      expect(builder.assetName, equals('test/bindings.dart'));
      expect(builder.buildMode, equals(BuildMode.release));
    });

    test('accepts optional parameters', () {
      const builder = ZigBuilder(
        assetName: 'test/bindings.dart',
        buildMode: BuildMode.debug,
        extraZigBuildArgs: ['-Dfoo=bar'],
      );
      expect(builder.buildMode, equals(BuildMode.debug));
      expect(builder.extraZigBuildArgs, equals(['-Dfoo=bar']));
    });
  });
}

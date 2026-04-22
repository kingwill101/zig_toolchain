import 'package:hooks/hooks.dart';
import 'package:native_toolchain_zig/native_toolchain_zig.dart';

void main(List<String> args) async {
  await build(args, (input, output) async {
    await const ZigBuilder(assetName: 'src/ffi.g.dart').run(
      input: input,
      output: output,
    );
  });
}

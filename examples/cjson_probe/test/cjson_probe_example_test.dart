import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

import 'package:code_assets/code_assets.dart';
import 'package:cjson_probe_example/src/ffi.g.dart' as bindings;
import 'package:ffi/ffi.dart' as pkg_ffi;
import 'package:test/test.dart';

import '../hook/build.dart' as build_hook;

typedef _ProbeJsonNative =
    bindings.api_abi_JsonProbeResult Function(
      ffi.Pointer<ffi.Uint8>,
      ffi.UintPtr,
    );
typedef _ProbeJsonDart =
    bindings.api_abi_JsonProbeResult Function(ffi.Pointer<ffi.Uint8>, int);

typedef _RootObjectHasKeyNative =
    ffi.Bool Function(
      ffi.Pointer<ffi.Uint8>,
      ffi.UintPtr,
      ffi.Pointer<ffi.Uint8>,
      ffi.UintPtr,
    );
typedef _RootObjectHasKeyDart =
    bool Function(ffi.Pointer<ffi.Uint8>, int, ffi.Pointer<ffi.Uint8>, int);

void main() {
  late Directory tempDirectory;
  late ffi.DynamicLibrary library;
  late _ProbeJsonDart probeJson;
  late _RootObjectHasKeyDart rootObjectHasKey;

  setUpAll(() async {
    tempDirectory = await Directory.systemTemp.createTemp(
      'cjson_probe_example_',
    );

    await testCodeBuildHook(
      mainMethod: build_hook.main,
      check: (input, output) async {
        expect(input.config.buildCodeAssets, isTrue);
        expect(output.assets.code, hasLength(1));

        final asset = output.assets.code.single;
        final assetFile = asset.file;
        expect(assetFile, isNotNull);

        final stagedLibrary = await File.fromUri(
          assetFile!,
        ).copy('${tempDirectory.path}/libcjson_probe_example.so');

        library = ffi.DynamicLibrary.open(stagedLibrary.path);
        probeJson = library.lookupFunction<_ProbeJsonNative, _ProbeJsonDart>(
          'probe_json',
        );
        rootObjectHasKey = library
            .lookupFunction<_RootObjectHasKeyNative, _RootObjectHasKeyDart>(
              'root_object_has_key',
            );
      },
    );
  });

  tearDownAll(() async {
    if (tempDirectory.existsSync()) {
      await tempDirectory.delete(recursive: true);
    }
  });

  test('build hook produces a library with the expected exported symbols', () {
    expect(
      File('${tempDirectory.path}/libcjson_probe_example.so').existsSync(),
      isTrue,
    );
  });

  test('probe_json reports aggregate document stats from vendored cJSON', () {
    final result = _withUtf8Bytes(
      '{"name":"dart","features":["ffi",true,null,3],"meta":{"stars":4}}',
      probeJson,
    );

    expect(result.status, equals(bindings.api_abi_JsonProbeStatus.ok));
    expect(result.root_kind, equals(bindings.api_abi_JsonValueKind.object));
    expect(result.top_level_length, equals(3));
    expect(result.object_count, equals(2));
    expect(result.array_count, equals(1));
    expect(result.string_count, equals(2));
    expect(result.number_count, equals(2));
    expect(result.bool_count, equals(1));
    expect(result.null_count, equals(1));
    expect(result.total_key_bytes, equals(21));
    expect(result.total_string_bytes, equals(7));
    expect(result.max_depth, equals(3));
  });

  test('probe_json surfaces invalid JSON and empty input', () {
    final empty = _withUtf8Bytes('', probeJson);
    expect(empty.status, equals(bindings.api_abi_JsonProbeStatus.empty_input));

    final invalid = _withUtf8Bytes('{"name": [1, 2, }', probeJson);
    expect(
      invalid.status,
      equals(bindings.api_abi_JsonProbeStatus.invalid_json),
    );
  });

  test('root_object_has_key searches direct object keys', () {
    const json = '{"name":"dart","meta":{"stars":4},"enabled":true}';

    expect(_withUtf8Pair(json, 'name', rootObjectHasKey), isTrue);
    expect(_withUtf8Pair(json, 'meta', rootObjectHasKey), isTrue);
    expect(_withUtf8Pair(json, 'missing', rootObjectHasKey), isFalse);
    expect(_withUtf8Pair('[1, 2, 3]', 'name', rootObjectHasKey), isFalse);
  });
}

T _withUtf8Bytes<T>(
  String text,
  T Function(ffi.Pointer<ffi.Uint8>, int) action,
) {
  final bytes = Uint8List.fromList(utf8.encode(text));
  final pointer = pkg_ffi.calloc<ffi.Uint8>(bytes.isEmpty ? 1 : bytes.length);

  try {
    if (bytes.isNotEmpty) {
      pointer.asTypedList(bytes.length).setAll(0, bytes);
    }
    return action(pointer, bytes.length);
  } finally {
    pkg_ffi.calloc.free(pointer);
  }
}

T _withUtf8Pair<T>(
  String left,
  String right,
  T Function(ffi.Pointer<ffi.Uint8>, int, ffi.Pointer<ffi.Uint8>, int) action,
) {
  final leftBytes = Uint8List.fromList(utf8.encode(left));
  final rightBytes = Uint8List.fromList(utf8.encode(right));
  final leftPointer = pkg_ffi.calloc<ffi.Uint8>(
    leftBytes.isEmpty ? 1 : leftBytes.length,
  );
  final rightPointer = pkg_ffi.calloc<ffi.Uint8>(
    rightBytes.isEmpty ? 1 : rightBytes.length,
  );

  try {
    if (leftBytes.isNotEmpty) {
      leftPointer.asTypedList(leftBytes.length).setAll(0, leftBytes);
    }
    if (rightBytes.isNotEmpty) {
      rightPointer.asTypedList(rightBytes.length).setAll(0, rightBytes);
    }

    return action(
      leftPointer,
      leftBytes.length,
      rightPointer,
      rightBytes.length,
    );
  } finally {
    pkg_ffi.calloc
      ..free(rightPointer)
      ..free(leftPointer);
  }
}

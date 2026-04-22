import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:typed_data';

import 'package:ffi/ffi.dart' as pkg_ffi;

import 'ffi.g.dart' as bindings;

/// Public parse status decoupled from the generated bindings.
enum JsonProbeStatus { ok, emptyInput, invalidJson }

/// Public value-kind enum decoupled from the generated bindings.
enum JsonValueKind {
  invalid,
  object,
  array,
  string,
  number,
  boolean,
  nullValue,
}

/// Aggregate metadata about a JSON document parsed by vendored cJSON.
final class JsonProbeResult {
  const JsonProbeResult({
    required this.status,
    required this.rootKind,
    required this.topLevelLength,
    required this.objectCount,
    required this.arrayCount,
    required this.stringCount,
    required this.numberCount,
    required this.boolCount,
    required this.nullCount,
    required this.totalKeyBytes,
    required this.totalStringBytes,
    required this.maxDepth,
  });

  factory JsonProbeResult._fromBindings(bindings.api_abi_JsonProbeResult raw) {
    return JsonProbeResult(
      status: _statusFromBindings(raw.status),
      rootKind: _kindFromBindings(raw.root_kind),
      topLevelLength: raw.top_level_length,
      objectCount: raw.object_count,
      arrayCount: raw.array_count,
      stringCount: raw.string_count,
      numberCount: raw.number_count,
      boolCount: raw.bool_count,
      nullCount: raw.null_count,
      totalKeyBytes: raw.total_key_bytes,
      totalStringBytes: raw.total_string_bytes,
      maxDepth: raw.max_depth,
    );
  }

  final JsonProbeStatus status;
  final JsonValueKind rootKind;
  final int topLevelLength;
  final int objectCount;
  final int arrayCount;
  final int stringCount;
  final int numberCount;
  final int boolCount;
  final int nullCount;
  final int totalKeyBytes;
  final int totalStringBytes;
  final int maxDepth;

  bool get isSuccess => status == JsonProbeStatus.ok;

  @override
  String toString() {
    return 'JsonProbeResult('
        'status: $status, '
        'rootKind: $rootKind, '
        'topLevelLength: $topLevelLength, '
        'objectCount: $objectCount, '
        'arrayCount: $arrayCount, '
        'stringCount: $stringCount, '
        'numberCount: $numberCount, '
        'boolCount: $boolCount, '
        'nullCount: $nullCount, '
        'totalKeyBytes: $totalKeyBytes, '
        'totalStringBytes: $totalStringBytes, '
        'maxDepth: $maxDepth'
        ')';
  }
}

/// Parses JSON bytes with vendored cJSON and returns aggregate stats.
JsonProbeResult probeJsonBytes(Uint8List bytes) {
  final dataPointer = pkg_ffi.calloc<ffi.Uint8>(
    bytes.isEmpty ? 1 : bytes.length,
  );

  try {
    if (bytes.isNotEmpty) {
      dataPointer.asTypedList(bytes.length).setAll(0, bytes);
    }
    return JsonProbeResult._fromBindings(
      bindings.probe_json(dataPointer, bytes.length),
    );
  } finally {
    pkg_ffi.calloc.free(dataPointer);
  }
}

/// Encodes [json] as UTF-8 before probing it with vendored cJSON.
JsonProbeResult probeJson(String json) {
  return probeJsonBytes(Uint8List.fromList(utf8.encode(json)));
}

/// Returns whether the parsed root object contains [key].
bool rootObjectHasKey(String json, String key) {
  final jsonBytes = Uint8List.fromList(utf8.encode(json));
  final keyBytes = Uint8List.fromList(utf8.encode(key));
  final jsonPointer = pkg_ffi.calloc<ffi.Uint8>(
    jsonBytes.isEmpty ? 1 : jsonBytes.length,
  );
  final keyPointer = pkg_ffi.calloc<ffi.Uint8>(
    keyBytes.isEmpty ? 1 : keyBytes.length,
  );

  try {
    if (jsonBytes.isNotEmpty) {
      jsonPointer.asTypedList(jsonBytes.length).setAll(0, jsonBytes);
    }
    if (keyBytes.isNotEmpty) {
      keyPointer.asTypedList(keyBytes.length).setAll(0, keyBytes);
    }

    return bindings.root_object_has_key(
      jsonPointer,
      jsonBytes.length,
      keyPointer,
      keyBytes.length,
    );
  } finally {
    pkg_ffi.calloc
      ..free(keyPointer)
      ..free(jsonPointer);
  }
}

JsonProbeStatus _statusFromBindings(bindings.api_abi_JsonProbeStatus value) {
  return switch (value) {
    bindings.api_abi_JsonProbeStatus.ok => JsonProbeStatus.ok,
    bindings.api_abi_JsonProbeStatus.empty_input => JsonProbeStatus.emptyInput,
    bindings.api_abi_JsonProbeStatus.invalid_json =>
      JsonProbeStatus.invalidJson,
  };
}

JsonValueKind _kindFromBindings(bindings.api_abi_JsonValueKind value) {
  return switch (value) {
    bindings.api_abi_JsonValueKind.invalid => JsonValueKind.invalid,
    bindings.api_abi_JsonValueKind.object => JsonValueKind.object,
    bindings.api_abi_JsonValueKind.array => JsonValueKind.array,
    bindings.api_abi_JsonValueKind.string => JsonValueKind.string,
    bindings.api_abi_JsonValueKind.number => JsonValueKind.number,
    bindings.api_abi_JsonValueKind.boolean => JsonValueKind.boolean,
    bindings.api_abi_JsonValueKind.null_value => JsonValueKind.nullValue,
  };
}

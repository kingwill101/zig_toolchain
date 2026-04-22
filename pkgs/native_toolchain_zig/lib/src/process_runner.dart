import 'dart:io';

import 'package:logging/logging.dart';
import 'package:meta/meta.dart';
import 'package:native_toolchain_zig/src/exception.dart';

/// Runs external processes with error handling and logging.
@internal
interface class ProcessRunner {
  /// Creates a [ProcessRunner] with the provided logger.
  const ProcessRunner(this.logger);

  /// The logger instance for recording process execution details.
  final Logger logger;

  /// Invokes an external executable with the given arguments.
  ///
  /// Throws [ZigProcessException] if the process exits with a non-zero code.
  Future<String> invoke(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Map<String, String>? environment,
  }) async {
    try {
      logger.info(
        'Invoking "$executable $arguments" '
        '${workingDirectory != null ? 'in directory $workingDirectory ' : ''}'
        'with environment: ${environment ?? {}}',
      );
      final result = await Process.run(
        executable,
        arguments,
        environment: environment,
        workingDirectory: workingDirectory,
      );
      if (result.exitCode != 0) {
        throw ZigProcessException(
          'Process finished with non-zero exit code: "$executable $arguments" '
          'with stdout: "${result.stdout}" and stderr: "${result.stderr}"',
        );
      }
      return result.stdout as String;
    } on ProcessException catch (exception, stackTrace) {
      logger.severe(
        'Failed to invoke "$executable $arguments"',
        exception,
        stackTrace,
      );
      rethrow;
    }
  }
}

/// Extension for invoking the `zig` executable.
@internal
extension InvokeZig on ProcessRunner {
  /// Invokes `zig` with the given arguments.
  ///
  /// Throws [ZigProcessException] if `zig` is not found or exits with error.
  Future<String> invokeZig(
    List<String> arguments, {
    String? workingDirectory,
    Map<String, String>? environment,
  }) async {
    try {
      return await invoke(
        'zig',
        arguments,
        workingDirectory: workingDirectory,
        environment: environment,
      );
    } on ProcessException catch (e) {
      throw ZigProcessException(
        'Failed to invoke zig; is it installed? '
        'For help installing Zig, see https://github.com/zigup/zigup',
        inner: e,
      );
    }
  }
}

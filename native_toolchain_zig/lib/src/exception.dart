import 'dart:io' show ProcessException;

import 'package:meta/meta.dart';

/// The base interface for exceptions surfaced by this package.
///
/// Catch this type when your code wants to handle any package-defined build or
/// validation failure without depending on the more specific exception class.
sealed class ZigBuildException implements Exception {
  /// Creates a [ZigBuildException].
  const ZigBuildException();
}

/// A validation failure detected before invoking `zig build`.
///
/// This exception is thrown when the package layout or Zig project metadata is
/// incomplete or inconsistent, such as when `build.zig.zon` cannot be parsed
/// or the expected Zig project directory cannot be resolved.
final class ZigValidationException implements ZigBuildException {
  /// Creates a [ZigValidationException] with a list of validation errors.
  const ZigValidationException(this.errors);

  /// The validation errors collected for this failure.
  final List<String> errors;

  /// Composes multiple operations that each return a result or throw.
  ///
  /// If any operation throws a [ZigValidationException], this collects all of
  /// the reported messages and throws a single combined
  /// [ZigValidationException].
  static List<T> compose<T>(List<T Function()> operations) {
    final errors = <String>[];
    final results = <T>[];

    for (final operation in operations) {
      try {
        results.add(operation());
      } on ZigValidationException catch (e) {
        errors.addAll(e.errors);
      }
    }

    if (errors.isNotEmpty) {
      throw ZigValidationException(errors);
    }

    return results;
  }

  @override
  String toString() => 'ZigValidationException(\n'
      '${errors.map((e) => '  • $e').join('\n')}\n'
      ')';
}

/// A process failure produced while running `zig` or a related command.
///
/// This wraps execution-time failures after validation has already succeeded.
/// When available, [inner] contains the original [ProcessException].
@experimental
final class ZigProcessException implements ZigBuildException {
  /// Creates a [ZigProcessException] with [message] and optional [inner].
  const ZigProcessException(
    this.message, {
    this.inner,
  });

  /// The human-readable description of the process failure.
  final String message;

  /// The underlying [ProcessException], if one was captured.
  final ProcessException? inner;

  @override
  String toString() => 'ZigProcessException('
      'message: $message, '
      'innerProcessException: ${inner ?? 'none'}'
      ')';
}

// NOTE: this is here so that end-users can't exhaustively pattern match
// (and thus gives us some API flexibility for new types)
// ignore: unused_element
final class _NoBreakingChangeForNewExceptions implements ZigBuildException {}

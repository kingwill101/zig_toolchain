import 'dart:io' show ProcessException;

import 'package:meta/meta.dart';

/// Base class for all Zig build-related exceptions.
sealed class ZigBuildException implements Exception {
  /// Creates a [ZigBuildException].
  const ZigBuildException();
}

/// Exceptions thrown during validation of Zig configuration.
final class ZigValidationException implements ZigBuildException {
  /// Creates a [ZigValidationException] with a list of validation errors.
  const ZigValidationException(this.errors);

  /// The list of validation errors encountered.
  final List<String> errors;

  /// Composes multiple operations that each return a result or throw.
  ///
  /// If any operation throws, collects all exceptions and throws a single
  /// [ZigValidationException] containing all error messages.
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

/// Exceptions thrown during Zig process execution.
@experimental
final class ZigProcessException implements ZigBuildException {
  /// Creates a [ZigProcessException] with [message] and optional [inner].
  const ZigProcessException(
    this.message, {
    this.inner,
  });

  /// The message associated with this [ZigProcessException].
  final String message;

  /// The inner [ProcessException], if this wraps around one.
  final ProcessException? inner;

  @override
  String toString() =>
      'ZigProcessException('
      'message: $message, '
      'innerProcessException: ${inner ?? 'none'}'
      ')';
}

// NOTE: this is here so that end-users can't exhaustively pattern match
// (and thus gives us some API flexibility for new types)
// ignore: unused_element
final class _NoBreakingChangeForNewExceptions implements ZigBuildException {}

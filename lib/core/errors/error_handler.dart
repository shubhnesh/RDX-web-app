import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app_exception.dart';
import 'error_logger.dart';
import 'error_mapper.dart';

/// Application-level guards and helpers.
///
/// Screen-level errors are presented via [FullScreenErrorView] inside the
/// widget tree. This class only captures truly uncaught errors and logs them.
class ErrorHandler {
  ErrorHandler._();

  static bool _installed = false;

  /// Call once from main() before runApp.
  static void install() {
    if (_installed) return;
    _installed = true;

    FlutterError.onError = (details) {
      ErrorLogger.log(
        details.exception,
        stackTrace: details.stack,
        context: 'FlutterError',
        operation: details.library,
      );
      // In debug keep the red screen; in release stay silent.
      if (kDebugMode) {
        FlutterError.presentError(details);
      }
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      ErrorLogger.log(
        error,
        stackTrace: stack,
        context: 'PlatformDispatcher',
      );
      return true; // handled
    };
  }

  /// Map + log a thrown value. Returns a safe [AppException].
  static AppException handle(
    Object error, {
    StackTrace? stackTrace,
    String? context,
    String? operation,
  }) {
    final mapped = ErrorMapper.map(error, stackTrace);
    ErrorLogger.log(
      mapped,
      stackTrace: stackTrace ?? mapped.stackTrace,
      context: context,
      operation: operation,
    );
    return mapped;
  }

  /// Run an async operation and convert any failure into [AppException].
  static Future<T> guard<T>(
    Future<T> Function() body, {
    String? context,
    String? operation,
  }) async {
    try {
      return await body();
    } catch (e, st) {
      Error.throwWithStackTrace(
        handle(e, stackTrace: st, context: context, operation: operation),
        st,
      );
    }
  }
}

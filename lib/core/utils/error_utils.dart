import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../errors/app_exception.dart';
import '../errors/error_mapper.dart';
import '../widgets/full_screen_error_view.dart';

/// Helpers for Riverpod screens that must swap the entire body for
/// [FullScreenErrorView] on failure.
extension AsyncValueErrorX<T> on AsyncValue<T> {
  /// True when this value represents a fatal error for the current screen.
  bool get isScreenError => hasError && !isLoading;

  /// Safe user message extracted via [ErrorMapper].
  String get userErrorMessage => ErrorMapper.userMessage(error);
}

/// Returns the first failed screen dependency, including a failed refresh that
/// still has stale data. Loading/retrying values are left to their shimmer.
AsyncValue<dynamic>? firstScreenError(
  List<AsyncValue<dynamic>> values,
) {
  for (final value in values) {
    if (value.isScreenError) return value;
  }
  return null;
}

/// Consistent full-screen presentation with technical details for failures.
Widget screenErrorView(
  Object error, {
  required VoidCallback onRetry,
  StackTrace? stackTrace,
  VoidCallback? onBack,
  String retryLabel = 'Try again',
  String fallbackMessage = 'Something went wrong',
  String? supportTextOverride,
}) {
  final mapped = ErrorMapper.map(error, stackTrace);
  return FullScreenErrorView(
    message: 'Technical error',
    supportText: supportTextOverride,
    diagnosticText: _technicalErrorDetails(error, mapped, fallbackMessage),
    onRetry: onRetry,
    retryLabel: retryLabel,
    onBack: onBack,
  );
}

String _technicalErrorDetails(
  Object error,
  AppException mapped,
  String fallbackMessage,
) {
  final technicalMessage = mapped.technicalMessage?.trim();
  final causeMessage = mapped.cause?.toString().trim();
  final errorMessage = error.toString().trim();
  final details = technicalMessage?.isNotEmpty == true
      ? technicalMessage
      : causeMessage?.isNotEmpty == true
          ? causeMessage
          : errorMessage;

  return [
    'Error code: ${mapped.code ?? 'not available'}',
    'Error type: ${mapped.type.name}',
    'Error message: ${details?.isNotEmpty == true ? details : fallbackMessage}',
  ].join('\n');
}

/// Builds either the normal child or a full-screen error.
///
/// Use this as the top-level body of any screen that depends on one or more
/// required AsyncValues.
Widget buildWithScreenError({
  required List<AsyncValue<dynamic>> values,
  required Widget Function() data,
  VoidCallback? onRetry,
  String fallbackMessage = 'Something went wrong',
}) {
  final failure = firstScreenError(values);
  if (failure != null) {
    if (onRetry != null) {
      return screenErrorView(
        failure.error!,
        stackTrace: failure.stackTrace,
        onRetry: onRetry,
      );
    }
    return _technicalErrorView(
      failure.error!,
      failure.stackTrace,
      fallbackMessage: fallbackMessage,
    );
  }
  return data();
}

/// Convenience for a single AsyncValue.
Widget whenScreenData<T>({
  required AsyncValue<T> value,
  required Widget Function(T data) data,
  Widget? loading,
  VoidCallback? onRetry,
  String fallbackMessage = 'Something went wrong',
}) {
  return value.when(
    data: data,
    loading: () => loading ?? const SizedBox.shrink(),
    error: (error, stackTrace) {
      if (onRetry != null) {
        return screenErrorView(
          error,
          stackTrace: stackTrace,
          onRetry: onRetry,
        );
      }
      return _technicalErrorView(
        error,
        stackTrace,
        fallbackMessage: fallbackMessage,
      );
    },
  );
}

Widget _technicalErrorView(
  Object error,
  StackTrace? stackTrace, {
  required String fallbackMessage,
}) {
  final mapped = ErrorMapper.map(error, stackTrace);
  return FullScreenErrorView(
    message: 'Technical error',
    supportText: null,
    diagnosticText: _technicalErrorDetails(error, mapped, fallbackMessage),
  );
}

/// Returns a whole-screen error when any required screen dependency failed.
Widget? screenErrorForValues({
  required List<AsyncValue<dynamic>> values,
  required VoidCallback onRetry,
  VoidCallback? onBack,
  String fallbackMessage = 'Something went wrong',
  String? supportText,
}) {
  final failure = firstScreenError(values);
  if (failure == null) return null;

  return screenErrorView(
    failure.error!,
    stackTrace: failure.stackTrace,
    onRetry: onRetry,
    onBack: onBack,
    fallbackMessage: fallbackMessage,
    supportTextOverride: supportText,
  );
}

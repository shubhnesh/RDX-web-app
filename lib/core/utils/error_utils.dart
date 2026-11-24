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

/// Builds either the normal child or a full-screen error.
///
/// Use this as the top-level body of any screen that depends on one or more
/// required AsyncValues.
Widget buildWithScreenError({
  required List<AsyncValue<dynamic>> values,
  required Widget Function() data,
  String fallbackMessage = 'Something went wrong',
}) {
  for (final v in values) {
    if (v.hasError && !v.isLoading) {
      final msg = ErrorMapper.userMessage(v.error);
      return FullScreenErrorView(
        message: msg.isNotEmpty ? msg : fallbackMessage,
      );
    }
  }
  return data();
}

/// Convenience for a single AsyncValue.
Widget whenScreenData<T>({
  required AsyncValue<T> value,
  required Widget Function(T data) data,
  Widget? loading,
  String fallbackMessage = 'Something went wrong',
}) {
  return value.when(
    data: data,
    loading: () => loading ?? const SizedBox.shrink(),
    error: (error, _) {
      final msg = ErrorMapper.userMessage(error);
      return FullScreenErrorView(
        message: msg.isNotEmpty ? msg : fallbackMessage,
      );
    },
  );
}

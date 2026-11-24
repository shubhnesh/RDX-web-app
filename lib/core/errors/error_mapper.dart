import 'dart:async' as async;
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';

import 'app_exception.dart';

/// Converts any thrown object into a predictable [AppException].
///
/// Never exposes technical details to the UI. User-facing messages stay
/// generic ("Something went wrong") unless a safer, more specific phrase is
/// already used by the product (auth codes, etc.).
class ErrorMapper {
  const ErrorMapper._();

  static AppException map(
    Object error, [
    StackTrace? stackTrace,
  ]) {
    if (error is AppException) {
      return error;
    }

    if (error is FirebaseAuthException) {
      return _mapFirebaseAuth(error, stackTrace);
    }

    if (error is FirebaseException) {
      return _mapFirebase(error, stackTrace);
    }

    if (error is SocketException) {
      return NetworkException(
        message: 'Something went wrong',
        technicalMessage: error.message,
        cause: error,
        stackTrace: stackTrace,
        code: 'socket',
      );
    }

    if (error is async.TimeoutException) {
      return TimeoutException(
        message: 'Something went wrong',
        technicalMessage: error.message,
        cause: error,
        stackTrace: stackTrace,
        code: 'timeout',
      );
    }

    if (error is FormatException || error is TypeError) {
      return ParsingException(
        message: 'Something went wrong',
        technicalMessage: error.toString(),
        cause: error,
        stackTrace: stackTrace,
      );
    }

    if (error is HttpException) {
      return NetworkException(
        message: 'Something went wrong',
        technicalMessage: error.message,
        cause: error,
        stackTrace: stackTrace,
      );
    }

    return UnknownException(
      message: 'Something went wrong',
      technicalMessage: error.toString(),
      cause: error,
      stackTrace: stackTrace,
    );
  }

  static AppException _mapFirebaseAuth(
    FirebaseAuthException e,
    StackTrace? stackTrace,
  ) {
    // Keep messages product-safe; do not leak codes or internal details.
    final String userMessage;
    switch (e.code) {
      case 'invalid-verification-code':
        userMessage = 'That code is incorrect. Please check and try again.';
        break;
      case 'session-expired':
        userMessage =
            'This code has expired. Tap Resend OTP to get a new one.';
        break;
      case 'invalid-phone-number':
        userMessage = 'That phone number looks invalid.';
        break;
      case 'too-many-requests':
        userMessage = 'Too many attempts. Please try again later.';
        break;
      case 'quota-exceeded':
        userMessage = 'Something went wrong';
        break;
      case 'app-not-authorized':
      case 'missing-client-identifier':
        userMessage = 'Something went wrong';
        break;
      case 'network-request-failed':
        userMessage = 'Something went wrong';
        break;
      case 'user-disabled':
        userMessage = 'Something went wrong';
        break;
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        userMessage = 'Something went wrong';
        break;
      default:
        userMessage = 'Something went wrong';
    }

    return AuthException(
      message: userMessage,
      technicalMessage: '${e.code}: ${e.message}',
      cause: e,
      stackTrace: stackTrace,
      code: e.code,
    );
  }

  static AppException _mapFirebase(
    FirebaseException e,
    StackTrace? stackTrace,
  ) {
    // FirebaseException covers Firestore, Storage, Functions, etc.
    switch (e.code) {
      case 'permission-denied':
        return PermissionException(
          message: 'Something went wrong',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'not-found':
        return NotFoundException(
          message: 'Something went wrong',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'unavailable':
      case 'deadline-exceeded':
        return NetworkException(
          message: 'Something went wrong',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'resource-exhausted':
        return RateLimitException(
          message: 'Something went wrong',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'already-exists':
        return ConflictException(
          message: 'Something went wrong',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'unauthenticated':
        return AuthException(
          message: 'Something went wrong',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      case 'cancelled':
        return NetworkException(
          message: 'Something went wrong',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
      default:
        if (e.plugin == 'firebase_storage') {
          return UploadException(
            message: 'Something went wrong',
            technicalMessage: e.message,
            cause: e,
            stackTrace: stackTrace,
            code: e.code,
          );
        }
        return ServerException(
          message: 'Something went wrong',
          technicalMessage: e.message,
          cause: e,
          stackTrace: stackTrace,
          code: e.code,
        );
    }
  }

  /// Convenience for Riverpod / AsyncValue error builders.
  static String userMessage(Object? error) {
    if (error == null) return 'Something went wrong';
    final mapped = map(error);
    return mapped.message.isNotEmpty ? mapped.message : 'Something went wrong';
  }
}

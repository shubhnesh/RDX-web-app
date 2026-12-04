import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/errors/error_handler.dart';
import '../services/auth_service.dart';

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

/// Live stream of the Firebase auth state — screens/router listen to this
/// to decide whether to show the login flow or the app.
final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges;
});

/// Holds transient OTP-flow state (verificationId, loading, error).
class OtpState {
  final String? verificationId;
  final bool isLoading;
  final String? error;
  final String phoneNumber;

  const OtpState({
    this.verificationId,
    this.isLoading = false,
    this.error,
    this.phoneNumber = '',
  });

  OtpState copyWith({
    String? verificationId,
    bool? isLoading,
    // Use a sentinel so callers can explicitly clear the error (pass null)
    // without it being silently overwritten on every unrelated update.
    Object? error = _unset,
    String? phoneNumber,
  }) {
    return OtpState(
      verificationId: verificationId ?? this.verificationId,
      isLoading: isLoading ?? this.isLoading,
      error: identical(error, _unset) ? this.error : error as String?,
      phoneNumber: phoneNumber ?? this.phoneNumber,
    );
  }
}

const _unset = Object();

class OtpController extends StateNotifier<OtpState> {
  final AuthService _authService;
  int _requestGeneration = 0;

  OtpController(this._authService) : super(const OtpState());

  Future<void> sendOtp(String phoneNumber) async {
    final requestGeneration = ++_requestGeneration;
    state = OtpState(
      isLoading: true,
      phoneNumber: phoneNumber,
    );
    try {
      await _authService.sendOtp(
        phoneNumber: phoneNumber,
        onCodeSent: (verificationId) {
          if (requestGeneration != _requestGeneration) return;
          state = state.copyWith(
              isLoading: false, verificationId: verificationId, error: null);
        },
        onError: (e) {
          if (requestGeneration != _requestGeneration) return;
          state = state.copyWith(
            isLoading: false,
            error: _friendlyError(e, operation: 'send OTP'),
          );
        },
        onAutoVerified: (_) {
          if (requestGeneration != _requestGeneration) return;
          state = state.copyWith(isLoading: false);
        },
      );
    } catch (e, stackTrace) {
      if (requestGeneration != _requestGeneration) return;
      state = state.copyWith(
        isLoading: false,
        error: state.error ??
            _friendlyError(
              e,
              stackTrace: stackTrace,
              operation: 'send OTP',
            ),
      );
    }
  }

  Future<bool> verifyOtp(String smsCode) async {
    if (state.verificationId == null) {
      state = state.copyWith(
        error: 'Verification session expired. Tap Resend OTP and try again.',
      );
      return false;
    }
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _authService.verifyOtp(
        verificationId: state.verificationId!,
        smsCode: smsCode,
      );
      state = state.copyWith(isLoading: false, error: null);
      return true;
    } catch (e, stackTrace) {
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(
          e,
          stackTrace: stackTrace,
          operation: 'verify OTP',
        ),
      );
      return false;
    }
  }

  Future<bool> signInWithGoogle() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final result = await _authService.signInWithGoogle();
      state = state.copyWith(isLoading: false);
      return result != null;
    } catch (e, stackTrace) {
      state = state.copyWith(
        isLoading: false,
        error: _friendlyError(
          e,
          stackTrace: stackTrace,
          operation: 'Google sign-in',
        ),
      );
      return false;
    }
  }

  String _friendlyError(
    Object error, {
    StackTrace? stackTrace,
    required String operation,
  }) {
    return ErrorHandler.handle(
      error,
      stackTrace: stackTrace,
      context: 'Authentication',
      operation: operation,
    ).message;
  }
}

final otpControllerProvider =
    StateNotifierProvider<OtpController, OtpState>((ref) {
  return OtpController(ref.watch(authServiceProvider));
});

import 'dart:async' show TimeoutException;

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:rdx_app/core/errors/app_exception.dart' as app;
import 'package:rdx_app/core/errors/error_mapper.dart';
import 'package:rdx_app/core/errors/error_type.dart';
import 'package:rdx_app/core/utils/error_utils.dart';
import 'package:rdx_app/core/widgets/full_screen_error_view.dart';
import 'package:rdx_app/providers/auth_provider.dart';
import 'package:rdx_app/screens/auth/login_screen.dart';
import 'package:rdx_app/services/auth_service.dart';

class _RateLimitedOtpController extends OtpController {
  _RateLimitedOtpController() : super(_UnusedAuthService()) {
    state = const OtpState(
      exception: app.RateLimitException(
        message: 'Too many attempts.',
        code: 'too-many-requests',
      ),
    );
  }

  @override
  Future<void> sendOtp(String phoneNumber) async {}
}

class _UnusedAuthService implements AuthService {
  @override
  Stream<User?> get authStateChanges => const Stream<User?>.empty();

  @override
  User? get currentUser => null;

  @override
  Future<void> sendOtp({
    required String phoneNumber,
    required void Function(String verificationId) onCodeSent,
    required void Function(FirebaseAuthException e) onError,
    required void Function(PhoneAuthCredential credential) onAutoVerified,
  }) async {}

  @override
  Future<UserCredential> verifyOtp({
    required String verificationId,
    required String smsCode,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<UserCredential?> signInWithGoogle() async => null;

  @override
  Future<void> signOut() async {}
}

void main() {
  group('ErrorMapper', () {
    test('does not expose unexpected technical details to users', () {
      final error = StateError('sensitive backend detail');

      expect(ErrorMapper.userMessage(error), 'Something went wrong');
      expect(ErrorMapper.map(error).technicalMessage, contains('sensitive'));
    });

    test('uses a safe, actionable message for invalid verification codes', () {
      final error = FirebaseAuthException(
        code: 'invalid-verification-code',
        message: 'internal auth detail',
      );

      expect(
        ErrorMapper.userMessage(error),
        'That code is incorrect. Please check and try again.',
      );
    });

    test('classifies Firebase Auth network failures as network errors', () {
      final error = FirebaseAuthException(
        code: 'network-request-failed',
        message: 'connection dropped',
      );

      expect(ErrorMapper.map(error).type, ErrorType.network);
      expect(
        ErrorMapper.userMessage(error),
        'No internet connection. Check your connection and try again.',
      );
    });

    test('classifies login attempt limits with the expected safe message', () {
      final error = FirebaseAuthException(
        code: 'too-many-requests',
        message: 'internal auth detail',
      );

      expect(ErrorMapper.map(error).type, ErrorType.rateLimit);
      expect(ErrorMapper.map(error).code, 'too-many-requests');
      expect(
        ErrorMapper.userMessage(error),
        contains('Too many attempts'),
      );
    });

    test('classifies request timeouts separately from validation errors', () {
      final error = TimeoutException('request timed out');

      expect(ErrorMapper.map(error).type, ErrorType.timeout);
      expect(
        ErrorMapper.userMessage(error),
        'The request timed out. Check your connection and try again.',
      );
    });

    test('classifies unavailable Cloud Functions as network errors', () {
      final error = FirebaseFunctionsException(
        code: 'unavailable',
        message: 'function unreachable',
      );

      expect(ErrorMapper.map(error).type, ErrorType.network);
      expect(
        ErrorMapper.userMessage(error),
        'Unable to reach the service. Check your connection and try again.',
      );
    });

    test('classifies Hive failures as local database errors', () {
      final error = HiveError('Cannot read, unknown typeId: 101.');

      expect(ErrorMapper.map(error).type, ErrorType.database);
      expect(ErrorMapper.map(error).code, 'hive');
      expect(ErrorMapper.map(error).technicalMessage, contains('typeId: 101'));
    });
  });

  testWidgets('full-screen error invokes its retry action', (tester) async {
    var retried = false;
    await tester.pumpWidget(
      MaterialApp(
        home: FullScreenErrorView(
          message: 'Could not load this page',
          onRetry: () {
            retried = true;
          },
        ),
      ),
    );

    await tester.tap(find.text('Try again'));

    expect(retried, isTrue);
  });

  testWidgets('login shows too-many-attempts errors in an alert dialog',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          otpControllerProvider.overrideWith(
            (ref) => _RateLimitedOtpController(),
          ),
        ],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1234567890');
    await tester.pump();
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Too many attempts'), findsOneWidget);
    expect(find.text('Too many attempts.'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('full-screen error offers Exit when there is no prior route',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: FullScreenErrorView(
          message: 'Could not load this page',
        ),
      ),
    );

    expect(find.text('Exit'), findsOneWidget);
  });

  testWidgets('full-screen error backs out when a prior route exists',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(
                      body: FullScreenErrorView(
                        message: 'Could not load this page',
                      ),
                    ),
                  ),
                );
              },
              child: const Text('Open error'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open error'));
    await tester.pumpAndSettle();
    expect(find.text('Back'), findsOneWidget);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Open error'), findsOneWidget);
  });

  testWidgets('full-screen error displays safe message without diagnostics',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => screenErrorView(
            FirebaseFunctionsException(
              code: 'permission-denied',
              message: 'Access blocked for this request',
            ),
            onRetry: () {},
          ),
        ),
      ),
    );

    expect(
      find.text('You do not have permission to access this information.'),
      findsOneWidget,
    );
    expect(find.textContaining('permission-denied'), findsNothing);
    expect(
        find.textContaining('Access blocked for this request'), findsNothing);
  });
}

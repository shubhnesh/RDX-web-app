import 'dart:async' show TimeoutException;

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/core/errors/error_mapper.dart';
import 'package:rdx_app/core/errors/error_type.dart';
import 'package:rdx_app/core/utils/error_utils.dart';
import 'package:rdx_app/core/widgets/full_screen_error_view.dart';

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

  testWidgets('full-screen error displays selectable technical details',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: FullScreenErrorView(
          message: 'Something went wrong',
          diagnosticText:
              'Debug details\nError code: permission-denied\nError message: access blocked',
        ),
      ),
    );

    expect(
        find.textContaining('Error code: permission-denied'), findsOneWidget);
    expect(
        find.textContaining('Error message: access blocked'), findsOneWidget);
  });

  testWidgets('screen error maps exception diagnostics for display',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => screenErrorView(
            FirebaseException(
              plugin: 'cloud_firestore',
              code: 'permission-denied',
              message: 'Access blocked for this request',
            ),
            onRetry: () {},
            showTechnicalDetails: true,
          ),
        ),
      ),
    );

    expect(
      find.textContaining('Error code: permission-denied'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Error message: Access blocked for this request'),
      findsOneWidget,
    );
  });
}

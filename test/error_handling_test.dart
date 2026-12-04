import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/core/errors/error_mapper.dart';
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
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/screens/auth/otp_screen.dart';

void main() {
  testWidgets('OTP field accepts backspace while editing', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: OtpScreen(phoneNumber: '+919876543210'),
        ),
      ),
    );

    final fieldFinder = find.byType(TextFormField);
    await tester.showKeyboard(fieldFinder);
    await tester.enterText(fieldFinder, '123');
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();

    final field = tester.widget<TextFormField>(fieldFinder);
    expect(field.controller?.text, '12');

    await tester.enterText(fieldFinder, '123456');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(tester.widget<TextFormField>(fieldFinder).controller?.text, '12345');

    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.widget<TextFormField>(fieldFinder).enabled, isTrue);
    expect(find.text('Verifying...'), findsNothing);
  });
}

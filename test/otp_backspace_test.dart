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

    final fieldFinder = find.byKey(const ValueKey('otp-text-input'));
    final thirdBoxFinder = find.byKey(const ValueKey('otp-box-2'));
    final sixthBoxFinder = find.byKey(const ValueKey('otp-box-5'));
    await tester.showKeyboard(fieldFinder);
    await tester.enterText(fieldFinder, '123');
    await tester.pump();
    expect(
      find.descendant(of: thirdBoxFinder, matching: find.text('3')),
      findsOneWidget,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final field = tester.widget<TextField>(fieldFinder);
    expect(field.controller?.text, '12');
    expect(
      find.descendant(of: thirdBoxFinder, matching: find.text('3')),
      findsNothing,
    );

    await tester.enterText(fieldFinder, '123456');
    await tester.pump();
    expect(
      find.descendant(of: sixthBoxFinder, matching: find.text('6')),
      findsOneWidget,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.widget<TextField>(fieldFinder).controller?.text, '12345');
    expect(
      find.descendant(of: sixthBoxFinder, matching: find.text('6')),
      findsNothing,
    );

    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.widget<TextField>(fieldFinder).enabled, isTrue);
    expect(find.text('Verifying...'), findsNothing);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/core/theme/app_colors.dart';
import 'package:rdx_app/widgets/order_reward_dialog.dart';

void main() {
  testWidgets('earned points dialog closes from all dismissal controls',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showOrderRewardDialog(context, points: 25),
              child: const Text('Show rewards'),
            ),
          ),
        ),
      ),
    );

    Future<void> openDialog() async {
      await tester.tap(find.text('Show rewards'));
      await tester.pumpAndSettle();
      expect(find.text('25 points'), findsOneWidget);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.stars_rounded)).color,
        AppColors.primaryRedDark,
      );
    }

    await openDialog();
    await tester.tap(find.text('OK, got it'));
    await tester.pumpAndSettle();
    expect(find.text('25 points'), findsNothing);

    await openDialog();
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.text('25 points'), findsNothing);

    await openDialog();
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(find.text('25 points'), findsNothing);
  });
}

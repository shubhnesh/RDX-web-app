import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/widgets/quantity_pill.dart';

void main() {
  testWidgets('disabled decrease keeps the quantity at one', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QuantityPill(
            quantity: 1,
            onDecrease: null,
            onIncrease: () {},
          ),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.remove));
    await tester.pump();

    expect(find.text('1'), findsOneWidget);
  });
}

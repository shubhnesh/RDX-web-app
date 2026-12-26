import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/screens/main/main_bottom_nav.dart';

void main() {
  testWidgets('bottom navigation labels select their matching tab indexes',
      (tester) async {
    final selectedIndexes = <int>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: MainBottomNav(
            selectedIndex: 0,
            onTap: selectedIndexes.add,
          ),
        ),
      ),
    );

    expect(find.text('Cart'), findsOneWidget);
    expect(find.text('Rewards'), findsOneWidget);
    expect(find.byIcon(Icons.stars_rounded), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Rewards')).dx,
      greaterThan(tester.getTopLeft(find.text('Cart')).dx),
    );

    for (final entry in const [
      ('Home', 0),
      ('Menu', 1),
      ('Orders', 2),
      ('Cart', 3),
      ('Rewards', 4),
    ]) {
      await tester.tap(find.text(entry.$1));
      expect(selectedIndexes.last, entry.$2);
    }
  });
}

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
            profileInitial: 'A',
          ),
        ),
      ),
    );

    expect(find.text('Cart'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.byKey(const Key('profile-nav-avatar')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const Key('profile-nav-avatar'))).dx,
      greaterThan(tester.getTopLeft(find.text('Cart')).dx),
    );

    for (final entry in const [
      ('Home', 0),
      ('Menu', 1),
      ('Orders', 2),
      ('Cart', 3),
      ('Profile', 4),
    ]) {
      await tester.tap(find.text(entry.$1));
      expect(selectedIndexes.last, entry.$2);
    }
  });
}

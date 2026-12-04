import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/screens/main/main_bottom_nav.dart';

void main() {
  testWidgets('shows Profile after Cart and reports its tab index',
      (tester) async {
    int? selectedIndex;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: MainBottomNav(
            selectedIndex: 0,
            onTap: (index) => selectedIndex = index,
          ),
        ),
      ),
    );

    expect(find.text('Cart'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Profile')).dx,
      greaterThan(tester.getTopLeft(find.text('Cart')).dx),
    );

    await tester.tap(find.text('Profile'));
    expect(selectedIndex, 4);
  });
}

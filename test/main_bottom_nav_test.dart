import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/screens/main/main_bottom_nav.dart';

void main() {
  testWidgets('shows the profile initial after Cart and reports its tab index',
      (tester) async {
    int? selectedIndex;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: MainBottomNav(
            selectedIndex: 0,
            onTap: (index) => selectedIndex = index,
            profileInitial: 'A',
          ),
        ),
      ),
    );

    expect(find.text('Cart'), findsOneWidget);
    expect(find.text('Profile'), findsNothing);
    expect(find.text('A'), findsOneWidget);
    expect(find.byKey(const Key('profile-nav-avatar')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const Key('profile-nav-avatar'))).dx,
      greaterThan(tester.getTopLeft(find.text('Cart')).dx),
    );

    await tester.tap(find.byKey(const Key('profile-nav-avatar')));
    expect(selectedIndex, 4);
  });
}

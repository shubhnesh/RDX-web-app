import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/address_model.dart';
import 'package:rdx_app/widgets/rdx_header.dart';

void main() {
  testWidgets('shows address, notifications, and profile shortcuts',
      (tester) async {
    var addressTapped = false;
    var profileTapped = false;
    var notificationsTapped = false;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: RdxHeader(
              address: const AddressModel(
                id: 'home',
                label: 'Home',
                tag: 'Home',
                addressLine: '123 Main Street',
                imageUrl: '',
              ),
              onAddressTap: () => addressTapped = true,
              onProfileTap: () => profileTapped = true,
              onNotificationsTap: () => notificationsTapped = true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Deliver to Home'), findsOneWidget);
    expect(find.text('123 Main Street'), findsOneWidget);
    final headerRect = tester.getRect(find.byType(RdxHeader));
    final addressIconRect =
        tester.getRect(find.byIcon(Icons.location_on_rounded));
    final notificationRect =
        tester.getRect(find.byKey(const ValueKey('notifications-icon-circle')));
    final profileRect =
        tester.getRect(find.byKey(const ValueKey('profile-icon-circle')));
    expect(addressIconRect.left, closeTo(headerRect.left, 2));
    expect(profileRect.right, closeTo(headerRect.right, 0.001));
    expect(notificationRect.left, lessThan(profileRect.left));
    expect(profileRect.left - notificationRect.right, lessThan(12));
    expect(find.byKey(const ValueKey('reward-points-pill')), findsNothing);
    expect(find.byTooltip('Profile'), findsOneWidget);
    expect(find.byTooltip('Notifications'), findsOneWidget);

    await tester.tap(find.text('Deliver to Home'));
    await tester.tap(find.byTooltip('Profile'));
    await tester.tap(find.byTooltip('Notifications'));

    expect(addressTapped, isTrue);
    expect(profileTapped, isTrue);
    expect(notificationsTapped, isTrue);
  });
}

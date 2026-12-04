import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/core/theme/app_colors.dart';
import 'package:rdx_app/models/address_model.dart';
import 'package:rdx_app/models/reward_models.dart';
import 'package:rdx_app/widgets/rdx_header.dart';

void main() {
  testWidgets('shows shared address and rewards without account shortcut',
      (tester) async {
    var addressTapped = false;
    var rewardsTapped = false;
    var notificationsTapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RdxHeader(
            address: const AddressModel(
              id: 'home',
              label: 'Home',
              tag: 'Home',
              addressLine: '123 Main Street',
              imageUrl: '',
            ),
            rewardWallet: const AsyncData(
              RewardWallet(
                enabled: true,
                balance: 42,
                totalEarned: 42,
                totalRedeemed: 0,
                maxRedeemableForOrder: 42,
                pointsToRupee: 1,
              ),
            ),
            onAddressTap: () => addressTapped = true,
            onRewardsTap: () => rewardsTapped = true,
            onNotificationsTap: () => notificationsTapped = true,
          ),
        ),
      ),
    );

    expect(find.text('Deliver to Home'), findsOneWidget);
    expect(find.text('123 Main Street'), findsOneWidget);
    expect(find.text('42'), findsOneWidget);

    final pointsButton = find.byKey(const ValueKey('reward-points-pill'));
    final pointsButtonRect = tester.getRect(pointsButton);
    final pointsPill = tester.widget<Container>(pointsButton);
    final pointsIconRect = tester.getRect(find.byIcon(Icons.stars_rounded));
    final pointsTextRect = tester.getRect(find.text('42'));
    expect(pointsButtonRect.width, greaterThan(60));
    expect(pointsButtonRect.height, lessThan(30));
    expect(
      (pointsPill.decoration as BoxDecoration).color,
      AppColors.border,
    );
    expect(pointsIconRect.center.dx, lessThan(pointsButtonRect.center.dx));
    expect(pointsIconRect.center.dx, lessThan(pointsTextRect.center.dx));
    expect(find.byTooltip('Open account'), findsNothing);
    expect(find.byTooltip('Notifications'), findsOneWidget);

    await tester.tap(find.text('Deliver to Home'));
    await tester.tap(find.text('42'));
    await tester.tap(find.byTooltip('Notifications'));

    expect(addressTapped, isTrue);
    expect(rewardsTapped, isTrue);
    expect(notificationsTapped, isTrue);
  });
}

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
      ),
    );

    expect(find.text('Deliver to Home'), findsOneWidget);
    expect(find.text('123 Main Street'), findsOneWidget);
    expect(find.text('42'), findsOneWidget);

    final pointsButton = find.byKey(const ValueKey('reward-points-pill'));
    final pointsButtonRect = tester.getRect(pointsButton);
    final headerRect = tester.getRect(find.byType(RdxHeader));
    final addressIconRect =
        tester.getRect(find.byIcon(Icons.location_on_rounded));
    final notificationRect =
        tester.getRect(find.byKey(const ValueKey('notifications-icon-circle')));
    final pointsButtonRight = pointsButtonRect.right;
    final notificationButtonLeft = notificationRect.left;
    final pointsPill = tester.widget<Container>(pointsButton);
    final pointsIconRect = tester.getRect(find.byIcon(Icons.stars_rounded));
    final pointsTextRect = tester.getRect(find.text('42'));
    expect(pointsButtonRect.width, greaterThan(55));
    expect(pointsButtonRect.height, lessThan(30));
    expect(addressIconRect.left, closeTo(headerRect.left, 2));
    expect(notificationRect.right, closeTo(headerRect.right, 0.001));
    expect(pointsButtonRect.center.dx, greaterThan(headerRect.center.dx));
    expect(
      notificationButtonLeft - pointsButtonRight,
      closeTo(50 * 0.65, 0.001),
    );
    expect(
      (pointsPill.decoration as BoxDecoration).color,
      AppColors.surfaceElevated,
    );
    expect(pointsPill.padding, EdgeInsets.zero);
    expect(pointsIconRect.left, greaterThan(pointsButtonRect.left));
    expect(pointsTextRect.left, greaterThan(pointsIconRect.right));
    expect(pointsTextRect.left - pointsIconRect.right, closeTo(5 * 0.65, 0.1));
    expect(find.byTooltip('Open account'), findsNothing);
    expect(find.byTooltip('Notifications'), findsOneWidget);

    await tester.tap(find.text('Deliver to Home'));
    await tester.tap(find.text('42'));
    await tester.tap(find.byTooltip('Notifications'));

    expect(addressTapped, isTrue);
    expect(rewardsTapped, isTrue);
    expect(notificationsTapped, isTrue);
  });

  testWidgets('keeps reward icon gap fixed as points grow to four digits',
      (tester) async {
    Widget buildHeader(int balance) {
      return ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: RdxHeader(
              address: null,
              rewardWallet: AsyncData(
                RewardWallet(
                  enabled: true,
                  balance: balance,
                  totalEarned: balance,
                  totalRedeemed: 0,
                  maxRedeemableForOrder: balance,
                  pointsToRupee: 1,
                ),
              ),
              onAddressTap: () {},
              onRewardsTap: () {},
              onNotificationsTap: () {},
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(buildHeader(999));
    final iconRect = tester.getRect(find.byIcon(Icons.stars_rounded));
    final threeDigitRect = tester.getRect(find.text('999'));
    final threeDigitGap = threeDigitRect.left - iconRect.right;

    await tester.pumpWidget(buildHeader(1000));
    final fourDigitRect = tester.getRect(find.text('1000'));
    final updatedIconRect = tester.getRect(find.byIcon(Icons.stars_rounded));

    expect(fourDigitRect.left, closeTo(threeDigitRect.left, 0.1));
    expect(fourDigitRect.left - updatedIconRect.right,
        closeTo(threeDigitGap, 0.1));
    expect(fourDigitRect.right, greaterThan(threeDigitRect.right));
  });
}

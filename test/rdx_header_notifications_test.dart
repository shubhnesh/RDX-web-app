import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/core/theme/app_colors.dart';
import 'package:rdx_app/models/customer_notification_model.dart';
import 'package:rdx_app/models/reward_models.dart';
import 'package:rdx_app/providers/notification_provider.dart';
import 'package:rdx_app/widgets/rdx_header.dart';

void main() {
  testWidgets('shows a red dot for notifications newer than last seen',
      (tester) async {
    final notification = CustomerNotification(
      id: 'notice-1',
      title: 'Order update',
      message: 'Your order is being prepared.',
      createdAt: DateTime(2026, 12, 11, 12),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationCurrentUserIdProvider.overrideWith(
            (ref) => 'header-test-user',
          ),
          customerNotificationsProvider.overrideWith(
            (ref) => Stream.value([notification]),
          ),
          notificationLastSeenAtProvider.overrideWith(
            (ref, userId) => 0,
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: RdxHeader(
              address: null,
              rewardWallet: const AsyncData(
                RewardWallet(
                  enabled: true,
                  balance: 0,
                  totalEarned: 0,
                  totalRedeemed: 0,
                  maxRedeemableForOrder: 0,
                  pointsToRupee: 1,
                ),
              ),
              onAddressTap: () {},
              onRewardsTap: () {},
              onNotificationsTap: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const ValueKey('new-notification-dot')), findsOneWidget);
    expect(
      tester
          .widget<Container>(
            find.byKey(const ValueKey('notifications-icon-circle')),
          )
          .decoration,
      const BoxDecoration(color: AppColors.border, shape: BoxShape.circle),
    );
    expect(find.byIcon(Icons.notifications_rounded), findsOneWidget);

    final containerRect = tester.getRect(
      find.byKey(const ValueKey('notifications-icon-circle')),
    );
    final iconRect = tester.getRect(find.byIcon(Icons.notifications_rounded));
    final dotRect = tester.getRect(
      find.byKey(const ValueKey('new-notification-dot')),
    );

    expect(containerRect.width, greaterThan(iconRect.width));
    expect(iconRect.center.dx, closeTo(containerRect.center.dx, 0.001));
    expect(iconRect.center.dy, closeTo(containerRect.center.dy, 0.001));
    expect(dotRect.overlaps(iconRect), isTrue);
  });
}

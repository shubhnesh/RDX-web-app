import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/reward_models.dart';
import 'package:rdx_app/providers/auth_provider.dart';
import 'package:rdx_app/providers/reward_provider.dart';
import 'package:rdx_app/screens/settings/rewards_screen.dart';
import 'package:rdx_app/widgets/shimmer_skeleton.dart';

class _TestUser implements User {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('loads reward activity ten items at a time with shimmer',
      (tester) async {
    final now = DateTime.now();
    final transactions = List.generate(
      12,
      (index) => RewardTransaction(
        id: 'transaction-$index',
        type: 'earn',
        points: 10,
        orderId: 'order-$index',
        balanceAfter: 10,
        discountInr: null,
        createdAt: now.subtract(Duration(minutes: index)),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => Stream.value(_TestUser()),
          ),
          rewardWalletProvider(0).overrideWith(
            (ref) => Stream.value(
              const RewardWallet(
                enabled: true,
                balance: 100,
                totalEarned: 100,
                totalRedeemed: 0,
                maxRedeemableForOrder: 0,
                pointsToRupee: 1,
              ),
            ),
          ),
          rewardTransactionsProvider.overrideWith(
            (ref) => Stream.value(transactions),
          ),
        ],
        child: const MaterialApp(home: RewardsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Order order-0'), findsOneWidget);
    expect(find.textContaining('Order order-9'), findsOneWidget);
    expect(find.textContaining('Order order-10'), findsNothing);

    await tester.drag(find.byType(ListView).last, const Offset(0, -1600));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Load more activity'));
    await tester.pump();

    expect(find.byType(Shimmer), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.textContaining('Order order-10'), findsOneWidget);
    expect(find.textContaining('Order order-11'), findsOneWidget);
  });
}

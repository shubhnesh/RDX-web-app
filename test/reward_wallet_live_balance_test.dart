import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/reward_models.dart';

void main() {
  group('live reward wallet balance', () {
    test('recalculates redeemable points when the wallet balance changes', () {
      const wallet = RewardWallet(
        enabled: true,
        balance: 2,
        totalEarned: 2,
        totalRedeemed: 0,
        maxRedeemableForOrder: 2,
        maxPointsPerOrder: 5,
        pointsToRupee: 1,
      );

      final updated = wallet.withLiveBalance(
        balance: 8,
        totalEarned: 8,
        totalRedeemed: 0,
        orderTotal: 20,
      );

      expect(updated.balance, 8);
      expect(updated.maxRedeemableForOrder, 5);
    });

    test('limits redemption by the order subtotal', () {
      const wallet = RewardWallet(
        enabled: true,
        balance: 8,
        totalEarned: 8,
        totalRedeemed: 0,
        maxRedeemableForOrder: 2,
        pointsToRupee: 2,
      );

      final updated = wallet.withLiveBalance(
        balance: 8,
        totalEarned: 8,
        totalRedeemed: 0,
        orderTotal: 5,
      );

      expect(updated.maxRedeemableForOrder, 2);
    });

    test('respects admin minimum points and configured rupee value', () {
      final wallet = RewardWallet.fromJson({
        'enabled': true,
        'balance': 8,
        'total_earned': 8,
        'total_redeemed': 0,
        'max_redeemable_for_order': 0,
        'minimum_redeem_points': 5,
        'max_points_per_order': 10,
        'points_to_rupee': 0.75,
      });

      final tooFewPoints = wallet.withLiveBalance(
        balance: 4,
        totalEarned: 4,
        totalRedeemed: 0,
        orderTotal: 10,
      );
      final validPoints = wallet.withLiveBalance(
        balance: 8,
        totalEarned: 8,
        totalRedeemed: 0,
        orderTotal: 10,
      );

      expect(tooFewPoints.maxRedeemableForOrder, 0);
      expect(validPoints.maxRedeemableForOrder, 8);
      expect(
        validPoints.maxRedeemableForOrder * validPoints.pointsToRupee,
        6,
      );
    });

    test('hides cancellation debt from the spendable wallet balance', () {
      const wallet = RewardWallet(
        enabled: true,
        balance: 0,
        totalEarned: 10,
        totalRedeemed: 0,
        maxRedeemableForOrder: 0,
        pointsToRupee: 1,
      );

      final updated = wallet.withLiveBalance(
        balance: -4,
        totalEarned: 0,
        totalRedeemed: 0,
        orderTotal: 100,
      );

      expect(updated.balance, 0);
      expect(updated.maxRedeemableForOrder, 0);
    });

    test('round-trips wallet settings for persistent caching', () {
      const wallet = RewardWallet(
        enabled: true,
        balance: 42,
        totalEarned: 50,
        totalRedeemed: 8,
        maxRedeemableForOrder: 25,
        minimumRedeemPoints: 5,
        maxPointsPerOrder: 30,
        pointsToRupee: 0.5,
      );

      final restored = RewardWallet.fromJson(wallet.toJson());

      expect(restored.toJson(), wallet.toJson());
    });

    test('round-trips reward transactions for persistent caching', () {
      final transaction = RewardTransaction(
        id: 'txn-1',
        type: 'earned',
        points: 12,
        orderId: 'order-1',
        balanceAfter: 34,
        discountInr: null,
        createdAt: DateTime.utc(2025, 5, 10, 12),
      );

      final restored = RewardTransaction.fromJson(transaction.toJson());

      expect(restored.id, transaction.id);
      expect(restored.type, transaction.type);
      expect(restored.points, transaction.points);
      expect(restored.orderId, transaction.orderId);
      expect(restored.balanceAfter, transaction.balanceAfter);
      expect(restored.discountInr, transaction.discountInr);
      expect(restored.createdAt, transaction.createdAt);
    });
  });
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import '../core/errors/error_handler.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/responsive.dart';
import '../models/address_model.dart';
import '../models/customer_notification_model.dart';
import '../models/reward_models.dart';
import '../providers/notification_provider.dart';

class RdxHeader extends ConsumerWidget {
  final AddressModel? address;
  final AsyncValue<RewardWallet> rewardWallet;
  final VoidCallback onAddressTap;
  final VoidCallback onRewardsTap;
  final VoidCallback onNotificationsTap;
  final bool transparent;

  const RdxHeader({
    super.key,
    required this.address,
    required this.rewardWallet,
    required this.onAddressTap,
    required this.onRewardsTap,
    required this.onNotificationsTap,
    this.transparent = false,
  });

  static String? accountInitial(String? fullName) {
    final trimmedName = fullName?.trim();
    return trimmedName == null || trimmedName.isEmpty
        ? null
        : String.fromCharCode(trimmedName.runes.first).toUpperCase();
  }

  Widget _addressButton(BuildContext context) {
    final selectedAddress = address;
    final addressLabel = selectedAddress?.label.trim();

    return Expanded(
      child: InkWell(
        onTap: onAddressTap,
        borderRadius: BorderRadius.circular(context.w(10)),
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: context.h(5),
            horizontal: context.w(3),
          ),
          child: Row(
            children: [
              Icon(
                Icons.location_on_rounded,
                color: AppColors.primaryRedDark,
                size: context.w(21),
              ),
              SizedBox(width: context.w(7)),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          fit: FlexFit.loose,
                          child: Text(
                            selectedAddress == null
                                ? 'Select delivery address'
                                : 'Deliver to ${addressLabel == null || addressLabel.isEmpty ? 'you' : addressLabel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodySmallSemi(context)
                                .copyWith(color: AppColors.textPrimary),
                          ),
                        ),
                        SizedBox(width: context.w(2)),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: AppColors.textOnDark,
                          size: context.w(20),
                        ),
                      ],
                    ),
                    if (selectedAddress != null)
                      Text(
                        selectedAddress.addressLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySmall(context)
                            .copyWith(color: AppColors.textOnDark),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rewardPointsButton(BuildContext context) {
    final statusLabel = rewardWallet.when(
      data: (wallet) => '${wallet.balance} reward points',
      loading: () => 'Loading reward points',
      error: (_, __) => 'Reward points unavailable. Open rewards to retry.',
    );

    return Semantics(
      button: true,
      label: statusLabel,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onRewardsTap,
          borderRadius: BorderRadius.circular(context.w(15)),
          child: SizedBox(
            width: context.w(100),
            height: context.h(32),
            child: Container(
              key: const ValueKey('reward-points-pill'),
              padding: EdgeInsets.symmetric(
                horizontal: context.w(2),
              ),
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(context.w(20)),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.stars_rounded,
                    color: AppColors.primaryRedDark,
                    size: context.w(20),
                  ),
                  SizedBox(width: context.w(4)),
                  rewardWallet.when(
                    data: (wallet) => Text(
                      wallet.balance.toString(),
                      style: AppTextStyles.bodySmallSemi(context).copyWith(
                        color: AppColors.textPrimary,
                        height: 1.1,
                      ),
                    ),
                    loading: () => SizedBox(
                      width: context.w(12),
                      height: context.w(12),
                      child: const CircularProgressIndicator(strokeWidth: 2),
                    ),
                    error: (_, __) => Icon(
                      Icons.refresh_rounded,
                      color: AppColors.textPrimary,
                      size: context.w(14),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _notificationsButton(
    BuildContext context, {
    required bool hasNewNotifications,
    required VoidCallback onTap,
  }) {
    return IconButton(
      onPressed: onTap,
      tooltip: 'Notifications',
      padding: EdgeInsets.zero,
      constraints: BoxConstraints.tightFor(
        width: context.w(36),
        height: context.h(36),
      ),
      icon: SizedBox(
        width: context.w(32),
        height: context.h(32),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              key: const ValueKey('notifications-icon-circle'),
              decoration: const BoxDecoration(
                color: AppColors.border,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: EdgeInsets.all(context.w(5)),
                child: Center(
                  child: Icon(
                    Icons.notifications_rounded,
                    color: AppColors.textPrimary,
                    size: context.w(20),
                  ),
                ),
              ),
            ),
            if (hasNewNotifications)
              Positioned(
                top: context.h(2),
                right: context.w(2),
                child: Container(
                  key: const ValueKey('new-notification-dot'),
                  width: context.w(7),
                  height: context.w(7),
                  decoration: const BoxDecoration(
                    color: AppColors.primaryRedDark,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(notificationCurrentUserIdProvider);
    final notificationsAsync = ref.watch(customerNotificationsProvider);
    final notifications = notificationsAsync.valueOrNull ?? const [];
    final latestNotificationAt = _latestNotificationAt(notifications);
    final lastSeenAt = userId == null
        ? null
        : ref.watch(notificationLastSeenAtProvider(userId));
    final hasNewNotifications = latestNotificationAt != null &&
        (lastSeenAt == null || latestNotificationAt > lastSeenAt);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.w(6),
        vertical: context.h(4),
      ),
      decoration: BoxDecoration(
        color: transparent ? Colors.transparent : AppColors.backgroundDark,
        borderRadius: BorderRadius.circular(context.w(12)),
      ),
      child: Row(
        children: [
          _addressButton(context),
          SizedBox(width: context.w(8)),
          _rewardPointsButton(context),
          SizedBox(width: context.w(4)),
          _notificationsButton(
            context,
            hasNewNotifications: hasNewNotifications,
            onTap: () {
              if (userId != null && latestNotificationAt != null) {
                ref
                    .read(notificationLastSeenAtProvider(userId).notifier)
                    .state = latestNotificationAt;
                unawaited(
                  CacheService.instance
                      .put(
                    CacheKeys.notificationLastSeen(userId),
                    latestNotificationAt,
                  )
                      .catchError((Object error, StackTrace stackTrace) {
                    ErrorHandler.handle(
                      error,
                      stackTrace: stackTrace,
                      context: 'Notification inbox',
                      operation: 'save last-seen notification',
                    );
                  }),
                );
              }
              onNotificationsTap();
            },
          ),
        ],
      ),
    );
  }

  static int? _latestNotificationAt(
    List<CustomerNotification> notifications,
  ) {
    int? latest;
    for (final notification in notifications) {
      final timestamp = notification.createdAt?.millisecondsSinceEpoch;
      if (timestamp != null && (latest == null || timestamp > latest)) {
        latest = timestamp;
      }
    }
    return latest;
  }
}

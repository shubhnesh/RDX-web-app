import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/responsive.dart';
import '../../models/order_model.dart';
import '../../providers/order_provider.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/contact_support_button.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/pay_pending_order_button.dart';

class TrackOrderScreen extends ConsumerStatefulWidget {
  final OrderModel? order;
  final bool showReturnToHome;

  const TrackOrderScreen({
    super.key,
    this.order,
    this.showReturnToHome = false,
  });

  @override
  ConsumerState<TrackOrderScreen> createState() => _TrackOrderScreenState();
}

class _TrackOrderScreenState extends ConsumerState<TrackOrderScreen>
    with WidgetsBindingObserver {
  OrderModel? _refreshedOrder;
  bool _isRefreshing = false;
  bool _isForeground = true;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshOrder());
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_isForeground) _refreshOrder();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
    if (_isForeground) _refreshOrder();
  }

  Future<void> _refreshOrder() async {
    if (_isRefreshing) return;

    final currentOrder =
        _refreshedOrder ?? widget.order ?? ref.read(orderControllerProvider);
    if (currentOrder == null) return;

    setState(() => _isRefreshing = true);
    try {
      final latestOrder =
          await ref.read(orderServiceProvider).fetchOrderById(currentOrder.id);
      if (!mounted) return;

      if (latestOrder == null) return;

      setState(() => _refreshedOrder = latestOrder);
    } catch (_) {
      // Keep the last known order visible when the network is unavailable.
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trackedOrder =
        _refreshedOrder ?? widget.order ?? ref.watch(orderControllerProvider);
    final gutter = context.screenGutter;
    final status = trackedOrder?.status;
    final isPreparing = status == OrderStatus.preparing;
    final isReady = status == OrderStatus.ready;
    final isDelivered = status == OrderStatus.delivered;
    final isCancelled = status == OrderStatus.cancelled;
    final isPaymentPending =
        trackedOrder?.paymentMethod == PaymentMethod.online &&
            trackedOrder?.isUnpaid == true &&
            !isCancelled;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        leading: Padding(
          padding: EdgeInsets.only(left: gutter),
          child: const AppBackButton(),
        ),
        title: Column(
          children: [
            Text('Track Order', style: AppTextStyles.h3(context)),
            if (trackedOrder != null)
              Text(
                trackedOrder.id,
                style: AppTextStyles.bodySmall(context).copyWith(
                  color: AppColors.textMuted,
                ),
              ),
          ],
        ),
      ),
      body: trackedOrder == null
          ? Column(
              children: [
                Expanded(
                  child: Center(
                    child: Text(
                      'No active order',
                      style: AppTextStyles.body(context),
                    ),
                  ),
                ),
                if (widget.showReturnToHome)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      gutter,
                      0,
                      gutter,
                      context.h(16),
                    ),
                    child: _returnToHomeButton(context),
                  ),
              ],
            )
          : Padding(
              padding: EdgeInsets.fromLTRB(
                gutter,
                context.h(12),
                gutter,
                context.h(12),
              ),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _orderDetailsSection(context, trackedOrder),
                    SizedBox(height: context.h(16)),
                    Container(
                      padding: EdgeInsets.fromLTRB(
                        context.w(20),
                        context.h(24),
                        context.w(20),
                        context.h(20),
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(context.h(14)),
                      ),
                      child: isCancelled
                          ? Padding(
                              padding:
                                  EdgeInsets.symmetric(vertical: context.w(24)),
                              child: Row(
                                children: [
                                  Icon(Icons.cancel_outlined,
                                      color: AppColors.primaryRedDark,
                                      size: context.h(28)),
                                  SizedBox(width: context.w(24)),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text('Order Cancelled',
                                            style:
                                                AppTextStyles.bodyLarge(context)
                                                    .copyWith(
                                                        fontWeight:
                                                            FontWeight.w600)),
                                        SizedBox(height: context.h(2)),
                                        Text('This order has been cancelled.',
                                            style:
                                                AppTextStyles.bodySmall(context)
                                                    .copyWith(
                                                        color: AppColors
                                                            .textMuted)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Column(
                              children: [
                                _statusStep(
                                  context,
                                  title: isPaymentPending
                                      ? 'Payment Pending'
                                      : 'Order Placed',
                                  subtitle: isPaymentPending
                                      ? 'Complete payment to confirm your order'
                                      : 'Your order has been received',
                                  time: DateFormat('h:mm a')
                                      .format(trackedOrder.placedAt),
                                  isDone: true,
                                  isActive: status == OrderStatus.pending,
                                  icon: Icons.check,
                                ),
                                _statusStep(
                                  context,
                                  title: 'Preparing Order',
                                  subtitle:
                                      'Chef is handcrafting your selection',
                                  time: null,
                                  isDone: isPreparing || isReady || isDelivered,
                                  isActive: isPreparing,
                                  icon: Icons.restaurant,
                                ),
                                _statusStep(
                                  context,
                                  title: 'Out for Delivery',
                                  subtitle: isReady
                                      ? 'Your order is ready and will be dispatched soon'
                                      : 'Courier will be assigned soon',
                                  time: null,
                                  isDone: isReady || isDelivered,
                                  isActive: isReady,
                                  icon: Icons.local_shipping_outlined,
                                ),
                                _statusStep(
                                  context,
                                  title: 'Delivered',
                                  subtitle: 'Enjoy your meal',
                                  time: null,
                                  isDone: isDelivered,
                                  isActive: false,
                                  icon: Icons.home_outlined,
                                  isLast: true,
                                ),
                              ],
                            ),
                    ),
                    SizedBox(height: context.h(16)),
                    if (trackedOrder.paymentMethod == PaymentMethod.online &&
                        trackedOrder.isUnpaid &&
                        trackedOrder.status != OrderStatus.cancelled) ...[
                      PayPendingOrderButton(
                        order: trackedOrder,
                        onPaymentComplete: (order) {
                          if (mounted) {
                            setState(() => _refreshedOrder = order);
                          }
                        },
                      ),
                      SizedBox(height: context.h(12)),
                    ],
                    const ContactSupportButton(),
                    if (widget.showReturnToHome) ...[
                      SizedBox(height: context.h(12)),
                      _returnToHomeButton(context),
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  Widget _returnToHomeButton(BuildContext context) {
    return CustomButton(
      label: 'Return to Home',
      type: CustomButtonType.secondary,
      onPressed: () => context.go(AppRoutes.home),
    );
  }

  Widget _orderDetailsSection(BuildContext context, OrderModel order) {
    final address = [
      order.deliveryAddress.trim(),
      order.deliverySubAddress.trim(),
    ].where((part) => part.isNotEmpty).join(', ');

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.w(16)),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(context.h(14)),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Details', style: AppTextStyles.bodyLargeSemi(context)),
          SizedBox(height: context.h(6)),
          _orderInfoRow(
            context,
            'Address',
            address.isEmpty ? 'Address not available' : address,
          ),
          SizedBox(height: context.h(8)),
          _orderInfoRow(
            context,
            'Mobile number',
            order.customerPhone.trim().isEmpty
                ? 'Not available'
                : order.customerPhone,
          ),
          SizedBox(height: context.h(12)),
          Text('Items', style: AppTextStyles.bodyLargeSemi(context)),
          SizedBox(height: context.h(6)),
          if (order.items.isEmpty)
            Text(
              'No item details available',
              style: AppTextStyles.bodySmall(context)
                  .copyWith(color: AppColors.textMuted),
            )
          else
            for (final item in order.items)
              Padding(
                padding: EdgeInsets.only(bottom: context.h(6)),
                child: Text(
                  '${item.quantity} × ${item.name}'
                  '${item.size?.trim().isNotEmpty == true ? ' (${item.size})' : ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySmall(context),
                ),
              ),
        ],
      ),
    );
  }

  Widget _orderInfoRow(BuildContext context, String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.bodySmall(context).copyWith(
            color: AppColors.textMuted,
          ),
        ),
        SizedBox(height: context.h(2)),
        Text(value, style: AppTextStyles.body(context)),
      ],
    );
  }

  Widget _statusStep(
    BuildContext context, {
    required String title,
    required String subtitle,
    required String? time,
    required bool isDone,
    required bool isActive,
    required IconData icon,
    bool isLast = false,
  }) {
    final color = isDone ? AppColors.primaryRedDark : AppColors.textMuted;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                height: context.h(48),
                width: context.w(48),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDone ? AppColors.primaryRedDark : Colors.transparent,
                  border: Border.all(color: color, width: context.w(2)),
                ),
                child: Icon(
                  icon,
                  color: isDone ? Colors.white : color,
                  size: context.h(18),
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: context.w(4),
                    margin: EdgeInsets.symmetric(vertical: context.h(4)),
                    color: isDone ? AppColors.primaryRedDark : AppColors.border,
                  ),
                ),
            ],
          ),
          SizedBox(width: context.w(16)),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                  bottom: isLast ? context.h(16) : context.h(36)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: AppTextStyles.bodyLarge(context).copyWith(
                            color: isDone || isActive
                                ? Colors.white
                                : AppColors.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: context.h(2)),
                        Text(
                          subtitle,
                          style: AppTextStyles.bodySmall(context).copyWith(
                            color: isActive
                                ? AppColors.primaryRedDark
                                : AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (time != null) ...[
                    SizedBox(width: context.w(16)),
                    Text(
                      time,
                      style: AppTextStyles.bodySmall(context).copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

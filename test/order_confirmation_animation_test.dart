import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/order_model.dart';
import 'package:rdx_app/providers/order_provider.dart';
import 'package:rdx_app/screens/order/order_confirmation_screen.dart';
import 'package:rdx_app/services/order_service.dart';

void main() {
  testWidgets('status icon reveals before confirmation content together',
      (tester) async {
    final order = OrderModel(
      id: 'order-1',
      customerName: 'Customer',
      customerPhone: '',
      deliveryAddress: 'Address',
      status: OrderStatus.pending,
      total: 0,
      createdAt: DateTime(2026),
      items: const [],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          orderControllerProvider.overrideWith((ref) {
            final controller = OrderController(_TestOrderService());
            controller.setCurrentOrder(order);
            return controller;
          }),
          orderByIdProvider(order.id).overrideWith((ref) => Stream.value(null)),
        ],
        child: MaterialApp(
          home: OrderConfirmationScreen(
            isCancelled: false,
            order: order,
          ),
        ),
      ),
    );
    await tester.pump();

    double opacityOf(Finder child) {
      final transition = tester.widget<FadeTransition>(
        find
            .ancestor(
              of: child,
              matching: find.byType(FadeTransition),
            )
            .first,
      );
      return transition.opacity.value;
    }

    final icon = find.byIcon(Icons.check_rounded);
    final title = find.text('Order Placed Successfully!');
    final summary = find.text('ORDER SUMMARY');
    final action = find.text('Track Order');

    expect(opacityOf(icon), 0);
    expect(opacityOf(title), 0);

    await tester.pump(const Duration(milliseconds: 720));
    expect(opacityOf(icon), 1);
    expect(opacityOf(title), 0);

    await tester.pump(const Duration(milliseconds: 600));
    final contentOpacity = opacityOf(title);
    expect(contentOpacity, greaterThan(0));
    expect(opacityOf(summary), contentOpacity);
    expect(opacityOf(action), contentOpacity);
  });
}

class _TestOrderService implements OrderService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

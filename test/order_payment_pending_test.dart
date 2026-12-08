import 'package:flutter_test/flutter_test.dart';

import 'package:rdx_app/models/order_model.dart';

void main() {
  test('payment-pending orders cannot advance through fulfillment', () {
    final status = OrderStatusX.fromString('payment_pending');

    expect(status, OrderStatus.paymentPending);
    expect(status.label, 'Awaiting payment');
    expect(status.advanceActionLabel, isNull);
    expect(status.nextStatus, isNull);
  });

  test('order JSON resolves COD aliases and current payment status', () {
    final order = OrderModel.fromJson({
      'id': 'ORD-1',
      'status': 'cancelled',
      'created_at': '2026-12-09T00:00:00.000Z',
      'payment_method': 'cash on deli',
      'payment_status': 'PAID',
      'order_source': 'app',
      'items': const [],
    });

    expect(order.paymentMethod, PaymentMethod.cash);
    expect(order.paymentMethodLabel, 'Cash on Delivery');
    expect(order.paymentStatus, PaymentStatus.paid);
    expect(order.createdAt, DateTime.utc(2026, 12, 9));
    expect(order.status, OrderStatus.cancelled);
  });
}

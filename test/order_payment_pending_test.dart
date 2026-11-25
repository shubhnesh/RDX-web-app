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
}

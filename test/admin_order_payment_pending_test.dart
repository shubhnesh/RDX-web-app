import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/order_model.dart' as admin;

void main() {
  test('admin treats unpaid app orders as awaiting payment, not pending', () {
    final status = admin.OrderStatusX.fromString('payment_pending');

    expect(status, admin.OrderStatus.paymentPending);
    expect(status.label, 'Awaiting payment');
    expect(status.nextStatus, isNull);
  });
}

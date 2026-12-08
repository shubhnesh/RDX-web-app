import 'package:flutter_test/flutter_test.dart';

import '../admin-lib/models/notification_model.dart';

void main() {
  test('notification target section survives serialization', () {
    final notification = NotificationModel(
      id: 'notice-1',
      title: 'Order update',
      message: 'Your order has been updated.',
      audience: NotificationAudience.allApp,
      createdAt: DateTime(2026, 12, 9),
      targetSection: NotificationTargetSection.order,
    );

    final serialized = notification.toCacheJson();
    final restored = NotificationModel.fromJson(serialized);

    expect(serialized['target_section'], 'order');
    expect(restored.targetSection, NotificationTargetSection.order);
  });
}

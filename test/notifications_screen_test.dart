import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/customer_notification_model.dart';
import 'package:rdx_app/providers/notification_provider.dart';
import 'package:rdx_app/screens/notifications/notifications_screen.dart';

void main() {
  testWidgets('shows broadcast notifications from the inbox provider',
      (tester) async {
    final notification = CustomerNotification(
      id: 'notice-1',
      title: 'Weekend offer',
      message: 'Enjoy a special offer on your next order.',
      createdAt: DateTime(2026, 12, 4, 13, 30),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerNotificationsProvider.overrideWith(
            (ref) => Stream.value([notification]),
          ),
        ],
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Weekend offer'), findsOneWidget);
    expect(
        find.text('Enjoy a special offer on your next order.'), findsOneWidget);
  });

  testWidgets('shows a useful empty state when there are no messages',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerNotificationsProvider.overrideWith(
            (ref) => Stream<List<CustomerNotification>>.value(const []),
          ),
        ],
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("You're all caught up"), findsOneWidget);
    expect(
      find.text('New updates and messages will show up here.'),
      findsOneWidget,
    );
  });

  testWidgets('does not expose backend permission errors to the user',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerNotificationsProvider.overrideWith(
            (ref) => Stream<List<CustomerNotification>>.error(
              Exception('cloud_firestore/permission-denied'),
            ),
          ),
        ],
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could not load notifications'), findsOneWidget);
    expect(
      find.text('We could not load notifications right now. Please try again.'),
      findsOneWidget,
    );
    expect(find.textContaining('permission-denied'), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('shows a tapped notification if inbox loading fails',
      (tester) async {
    final notification = CustomerNotification(
      id: 'notice-tapped',
      title: 'Order update',
      message: 'Your order is being prepared.',
      createdAt: DateTime(2026, 12, 4, 13, 30),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerNotificationsProvider.overrideWith(
            (ref) => Stream<List<CustomerNotification>>.error(
              Exception('cloud_firestore/permission-denied'),
            ),
          ),
        ],
        child: MaterialApp(
          home: NotificationsScreen(initialNotification: notification),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Order update'), findsOneWidget);
    expect(find.text('Your order is being prepared.'), findsOneWidget);
    expect(find.text('Could not load notifications'), findsNothing);
  });
}

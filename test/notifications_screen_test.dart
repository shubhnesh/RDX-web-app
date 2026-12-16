import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rdx_app/core/router/app_router.dart';
import 'package:rdx_app/models/customer_notification_model.dart';
import 'package:rdx_app/providers/notification_provider.dart';
import 'package:rdx_app/screens/notifications/notifications_screen.dart';
import 'package:rdx_app/widgets/screen_loading_shimmers.dart';
import 'package:rdx_app/widgets/shimmer_skeleton.dart';

void main() {
  testWidgets('shows a shimmer while waiting for the notification inbox',
      (tester) async {
    final controller = StreamController<List<CustomerNotification>>();
    addTearDown(() async {
      if (!controller.isClosed) await controller.close();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerNotificationsProvider.overrideWith(
            (ref) => controller.stream,
          ),
        ],
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );
    await tester.pump();

    expect(find.byType(NotificationsLoadingShimmer), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await controller.close();
  });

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

  testWidgets('groups notifications under date headings', (tester) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 12);
    final yesterday = DateTime(now.year, now.month, now.day - 1, 12);
    final notifications = [
      CustomerNotification(
        id: 'notice-yesterday',
        title: 'Yesterday update',
        message: 'A previous update.',
        createdAt: yesterday,
      ),
      CustomerNotification(
        id: 'notice-today-2',
        title: 'Second update',
        message: 'Another update today.',
        createdAt: today.add(const Duration(hours: 1)),
      ),
      CustomerNotification(
        id: 'notice-today-1',
        title: 'First update',
        message: 'An update today.',
        createdAt: today,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerNotificationsProvider.overrideWith(
            (ref) => Stream.value(notifications),
          ),
        ],
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.byType(Divider), findsOneWidget);
    expect(find.text('Second update'), findsOneWidget);
    expect(find.text('First update'), findsOneWidget);
    expect(find.text('Yesterday update'), findsOneWidget);
  });

  testWidgets('loads notifications ten at a time with a shimmer page',
      (tester) async {
    final notifications = List.generate(
      12,
      (index) => CustomerNotification(
        id: 'notice-$index',
        title: 'Notice $index',
        message: 'Notification message $index.',
        createdAt: DateTime.now().subtract(Duration(minutes: index)),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerNotificationsProvider.overrideWith(
            (ref) => Stream.value(notifications),
          ),
        ],
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Notice 0'), findsOneWidget);
    expect(find.text('Notice 9'), findsOneWidget);
    expect(find.text('Notice 10'), findsNothing);

    await tester.drag(find.byType(ListView), const Offset(0, -1600));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Load more notifications'));
    await tester.pump();

    expect(find.byType(Shimmer), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('Notice 10'), findsOneWidget);
    expect(find.text('Notice 11'), findsOneWidget);
  });

  testWidgets('tapping an order notification opens order history',
      (tester) async {
    final notification = CustomerNotification(
      id: 'notice-order',
      title: 'Order update',
      message: 'Your order status has changed.',
      createdAt: DateTime.now(),
      targetSection: 'order',
    );
    final router = GoRouter(
      initialLocation: AppRoutes.notifications,
      routes: [
        GoRoute(
          path: AppRoutes.notifications,
          builder: (_, __) => const NotificationsScreen(),
        ),
        GoRoute(
          path: AppRoutes.orders,
          builder: (_, __) => const Scaffold(
            body: Center(child: Text('Orders destination')),
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerNotificationsProvider.overrideWith(
            (ref) => Stream.value([notification]),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Order update'));
    await tester.pumpAndSettle();

    expect(find.text('Orders destination'), findsOneWidget);
    router.dispose();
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

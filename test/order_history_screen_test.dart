import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/order_model.dart';
import 'package:rdx_app/providers/auth_provider.dart';
import 'package:rdx_app/providers/order_history_provider.dart';
import 'package:rdx_app/providers/order_provider.dart';
import 'package:rdx_app/services/order_service.dart';
import 'package:rdx_app/screens/order/order_history_tab.dart';

void main() {
  testWidgets('order history loads additional order pages on demand',
      (tester) async {
    tester.view.physicalSize = const Size(500, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _PagedOrderService([
      UserOrdersPage(
          items: [_order('order-1', 'First order item')], hasMore: true),
      UserOrdersPage(
        items: [
          _order(
            'order-2',
            'Second order item',
            orderNotes: 'Ring the bell',
            itemNotes: 'No onions',
          ),
        ],
        hasMore: false,
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => const Stream<User?>.empty()),
          orderServiceProvider.overrideWith((ref) => service),
          userOrdersProvider.overrideWith(
            (ref) => Stream.value(const <OrderModel>[]),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: OrderHistoryTab())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('First order item'), findsOneWidget);
    expect(service.requestCount, 1);

    await tester.scrollUntilVisible(
      find.text('Load more orders'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Load more orders'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Second order item'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Second order item'), findsOneWidget);
    expect(service.requestCount, 2);

    await tester.tap(find.text('Second order item'));
    await tester.pumpAndSettle();

    expect(find.text('Order instructions'), findsOneWidget);
    expect(find.text('Ring the bell'), findsOneWidget);
    expect(find.text('Notes: No onions'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

OrderModel _order(
  String id,
  String itemName, {
  String? orderNotes,
  String? itemNotes,
}) =>
    OrderModel.fromJson({
      'id': id,
      'created_at': DateTime(2026, 1, 1),
      'status': 'delivered',
      'total': 25,
      'notes': orderNotes,
      'items': [
        {
          'name': itemName,
          'quantity': 1,
          'price': 25,
          'notes': itemNotes,
        },
      ],
    });

class _PagedOrderService implements OrderService {
  _PagedOrderService(this.pages);

  final List<UserOrdersPage> pages;
  int requestCount = 0;

  @override
  Future<UserOrdersPage> fetchUserOrdersPage({
    UserOrdersPageCursor? cursor,
    int pageSize = OrderService.defaultUserOrdersPageSize,
  }) async {
    final page = pages[requestCount];
    requestCount++;
    return page;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

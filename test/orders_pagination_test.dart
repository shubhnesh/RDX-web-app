import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/order_model.dart';
import 'package:rdx_app/providers/order_history_provider.dart';
import 'package:rdx_app/services/order_service.dart';

void main() {
  test('loads order pages, deduplicates items, and stops at the last page',
      () async {
    final service = _PagedOrderService([
      UserOrdersPage(items: [_order('order-1')], hasMore: true),
      UserOrdersPage(
        items: [_order('order-1'), _order('order-2')],
        hasMore: false,
      ),
    ]);
    final controller = OrdersPaginationController(service);
    addTearDown(controller.dispose);

    await Future<void>.delayed(Duration.zero);
    expect(controller.state.items.map((order) => order.id), ['order-1']);
    expect(controller.state.hasMore, isTrue);

    await controller.loadMore();
    expect(
      controller.state.items.map((order) => order.id),
      ['order-1', 'order-2'],
    );
    expect(controller.state.hasMore, isFalse);
    expect(service.requestCount, 2);

    await controller.loadMore();
    expect(service.requestCount, 2);
  });
}

OrderModel _order(String id) => OrderModel.fromJson({
      'id': id,
      'created_at': DateTime(2026, 1, 1),
      'items': const [],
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

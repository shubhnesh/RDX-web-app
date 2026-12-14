import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/core/cache/paginated_result.dart';
import 'package:rdx_app/models/menu_item_model.dart';
import 'package:rdx_app/providers/product_provider.dart';
import 'package:rdx_app/services/product_service.dart';

void main() {
  test('loads products in pages and stops when the final page is reached',
      () async {
    final service = _PagedProductService([
      [_product('item-1')],
      [_product('item-2')],
    ]);
    final controller = ProductsPaginationController(service);
    addTearDown(controller.dispose);

    await Future<void>.delayed(Duration.zero);
    expect(controller.state.items.map((item) => item.id), ['item-1']);
    expect(controller.state.hasMore, isTrue);

    await controller.loadMore();
    expect(
      controller.state.items.map((item) => item.id),
      ['item-1', 'item-2'],
    );
    expect(controller.state.hasMore, isFalse);
    expect(service.requestedPages, [0, 1]);

    await controller.loadMore();
    expect(service.requestedPages, [0, 1]);
  });
}

MenuItemModel _product(String id) => MenuItemModel.fromJson({
      'id': id,
      'name': id,
    });

class _PagedProductService implements ProductService {
  _PagedProductService(this.pages);

  final List<List<MenuItemModel>> pages;
  final requestedPages = <int>[];

  @override
  Future<PaginatedResult<MenuItemModel>> fetchProductsPage({
    int page = 0,
    int pageSize = ProductService.defaultPageSize,
    bool forceRefresh = false,
  }) async {
    requestedPages.add(page);
    return PaginatedResult(
      items: pages[page],
      page: page,
      pageSize: pageSize,
      hasMore: page + 1 < pages.length,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

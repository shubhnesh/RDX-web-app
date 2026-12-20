import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/core/cache/paginated_result.dart';
import 'package:rdx_app/models/menu_item_model.dart';
import 'package:rdx_app/providers/product_provider.dart';
import 'package:rdx_app/services/product_service.dart';

void main() {
  test('loads all product pages for a global menu search or quick pick',
      () async {
    final service = _PagedProductService([
      [_product('item-1')],
      [
        MenuItemModel.fromJson({
          'id': 'shake',
          'name': 'Rare Shake',
          'category': 'Beverages',
          'sub_category': 'Shakes',
        }),
      ],
    ]);
    final container = ProviderContainer(
      overrides: [productServiceProvider.overrideWithValue(service)],
    );
    addTearDown(container.dispose);

    final pagination = container.read(productsPaginationProvider.notifier);
    await Future<void>.delayed(Duration.zero);
    container.read(searchQueryProvider.notifier).state = 'rare';
    await pagination.loadAll();

    expect(
      container.read(menuProductsProvider).asData!.value.map((p) => p.id),
      ['shake'],
    );

    container.read(searchQueryProvider.notifier).state = '';
    container.read(menuProvider.notifier).state = 'Shakes';
    expect(
      container.read(menuProductsProvider).asData!.value.map((p) => p.id),
      ['shake'],
    );
    expect(service.requestedPages, [0, 1]);
  });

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

  test('refresh preserves already loaded menu pages', () async {
    final service = _PagedProductService([
      [_product('item-1')],
      [_product('item-2')],
    ]);
    final controller = ProductsPaginationController(service);
    addTearDown(controller.dispose);

    await Future<void>.delayed(Duration.zero);
    await controller.loadMore();
    await controller.refresh(forceRefresh: false);

    expect(
      controller.state.items.map((item) => item.id),
      ['item-1', 'item-2'],
    );
  });

  test('search reload clears old menu pages before loading', () async {
    final service = _PagedProductService([
      [_product('item-1')],
      [_product('item-2')],
    ]);
    final controller = ProductsPaginationController(service);
    addTearDown(controller.dispose);

    await Future<void>.delayed(Duration.zero);
    await controller.loadMore();
    final reload = controller.loadInitial(preserveItems: false);
    expect(controller.state.items, isEmpty);
    await reload;

    expect(
      controller.state.items.map((item) => item.id),
      ['item-1'],
    );
  });

  test('retains the original exception for menu error diagnostics', () async {
    final error = FirebaseException(
      plugin: 'cloud_firestore',
      code: 'permission-denied',
      message: 'Test permission failure',
    );
    final controller = ProductsPaginationController(
      _FailingPagedProductService(error),
    );
    addTearDown(controller.dispose);

    await Future<void>.delayed(Duration.zero);

    expect(controller.state.error, same(error));
  });

  test(
      'menu search matches category, subcategory, tags, preparation, and '
      'regionality', () async {
    final service = _PagedProductService([
      [
        MenuItemModel(
          id: 'item-1',
          name: 'Butter Chicken',
          description: '',
          category: 'Main Course',
          subCategory: 'Punjabi',
          tags: const ['Chef Special'],
          preparation: 'Tandoori',
          regionality: 'North Indian',
        ),
      ],
    ]);
    final container = ProviderContainer(
      overrides: [productServiceProvider.overrideWithValue(service)],
    );
    addTearDown(container.dispose);

    container.read(productsPaginationProvider.notifier);
    await Future<void>.delayed(Duration.zero);

    for (final query in [
      'main course',
      'punjabi',
      'chef special',
      'tandoori',
      'north indian',
    ]) {
      container.read(searchQueryProvider.notifier).state = query;
      expect(
        container.read(menuProductsProvider).asData!.value.map((p) => p.id),
        ['item-1'],
        reason: 'Expected "$query" to match the corresponding item field',
      );
    }

    container.read(searchQueryProvider.notifier).state = 'not a match';
    expect(container.read(menuProductsProvider).asData!.value, isEmpty);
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

class _FailingPagedProductService implements ProductService {
  _FailingPagedProductService(this.error);

  final Object error;

  @override
  Future<PaginatedResult<MenuItemModel>> fetchProductsPage({
    int page = 0,
    int pageSize = ProductService.defaultPageSize,
    bool forceRefresh = false,
  }) async {
    throw error;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

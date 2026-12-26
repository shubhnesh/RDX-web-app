import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import '../core/cache/paginated_result.dart';
import '../models/product_model.dart';
import '../services/product_service.dart';
import 'filter_provider.dart';

final productServiceProvider =
    Provider<ProductService>((ref) => ProductService());

final productsProvider = StreamProvider<List<ProductModel>>((ref) {
  return ref.watch(productServiceProvider).watchProducts();
});

final popularProductsProvider = Provider<AsyncValue<List<ProductModel>>>((ref) {
  return ref.watch(productsProvider).whenData(
        (products) => products
            .where((product) {
              if (product.isConfiguredExtra) return false;
              return product.tags.any((tag) {
                final normalizedTag = tag.trim().toLowerCase();
                return normalizedTag == 'bestseller' ||
                    normalizedTag == 'popular';
              });
            })
            .take(8)
            .toList(),
      );
});

final topSellingProductsProvider =
    FutureProvider<List<ProductModel>>((ref) async {
  final products =
      await ref.watch(productServiceProvider).fetchTopSellingProducts();
  return products.where((product) => !product.isConfiguredExtra).toList();
});

final productsStreamProvider = productsProvider;

final searchQueryProvider = StateProvider<String>((ref) => '');

/// Restored for compatibility with other screens that still reference
/// these — the type/value filter in filter_provider.dart
/// (`selectedFilterTypeProvider` / `selectedFilterValueProvider`) is
/// independent of these and only drives `menuProductsProvider`.
final selectedCategoryProvider = StateProvider<String>((ref) => 'All');

/// Home category/subcategory browse selection, e.g. "Shakes" or "Combos".
/// When set, Menu filters by the matching category or subcategory.
final menuProvider = StateProvider<String?>((ref) => null);

/// Changes whenever Home asks Menu to open a category/subcategory view.
final menuBrowseRequestProvider = StateProvider<int>((ref) => 0);

/// Categories are derived from the categories already stored on
/// Firestore `menu_items` documents. No category names are hardcoded
/// here.
final menuCategoriesProvider = Provider<AsyncValue<List<String>>>((ref) {
  final productsAsync = ref.watch(productsProvider);

  return productsAsync.whenData((products) {
    final categories = products
        .where((product) => !product.isDip && !product.isConfiguredExtra)
        .map((product) => product.category.trim())
        .where((category) => category.isNotEmpty)
        .toSet()
        .toList();

    categories.sort(
      (a, b) => a.toLowerCase().compareTo(b.toLowerCase()),
    );

    return categories;
  });
});

final filteredProductsProvider =
    Provider<AsyncValue<List<ProductModel>>>((ref) {
  final productsAsync = ref.watch(productsProvider);
  final query = ref.watch(searchQueryProvider).trim().toLowerCase();
  final category = ref.watch(selectedCategoryProvider);

  return productsAsync.whenData((products) {
    return products.where((p) {
      if (p.isConfiguredExtra) return false;
      final matchesQuery = _matchesProductSearch(p, query);

      final matchesCategory = category == 'All' || p.category == category;

      return matchesQuery && matchesCategory;
    }).toList();
  });
});

/// Menu products follow server-provided filter/sort IDs. Search and Home
/// Quick Pick constraints are applied locally while preserving server order.
///
/// When [menuProvider] holds a Home browse label (e.g. "Shakes"),
/// results are further narrowed to the matching category/subcategory.
final menuProductsProvider = Provider<AsyncValue<List<ProductModel>>>((ref) {
  final pageState = ref.watch(productsPaginationProvider);
  final query = ref.watch(searchQueryProvider).trim().toLowerCase();
  final filterResult = ref.watch(menuFilterResultProvider);
  final quickPickSub = ref.watch(menuProvider);

  List<ProductModel> presentResults(List<ProductModel> products) {
    return products.where((product) {
      if (product.isDip || product.isConfiguredExtra) return false;

      if (!_matchesProductSearch(product, query)) return false;

      // Home browse filters may target either a category or subcategory.
      // Accept exact or loose plural/partial matches (Pizza/Pizzas, etc.).
      if (quickPickSub != null && quickPickSub.trim().isNotEmpty) {
        final pick = quickPickSub.trim().toLowerCase();
        final subcategory = product.subCategory.trim().toLowerCase();
        final category = product.category.trim().toLowerCase();
        bool matches(String value) {
          if (value.isEmpty) return false;
          return value == pick ||
              value == '${pick}s' ||
              pick == '${value}s' ||
              value.contains(pick) ||
              pick.contains(value);
        }

        if (!matches(subcategory) && !matches(category)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  if (pageState.error != null && pageState.items.isEmpty) {
    return AsyncError<List<ProductModel>>(
      pageState.error!,
      StackTrace.current,
    );
  }
  // if (pageState.isLoading && pageState.items.isEmpty) {
  //   return const AsyncLoading<List<ProductModel>>();
  // }

//   return filterResult?.when(
//         data: (_) => AsyncData(presentResults(pageState.items)),
//         loading: () => const AsyncLoading<List<ProductModel>>(),
//         error: (error, stackTrace) =>
//             AsyncError<List<ProductModel>>(error, stackTrace),
//       ) ??
//       AsyncData(presentResults(pageState.items));
// });

  // Prefer already-loaded page items while a filter request is in flight.
  // Only show full-grid shimmer when there is truly nothing to display yet.
  final hasVisibleItems = pageState.items.isNotEmpty;
  if (pageState.isLoading && !hasVisibleItems) {
    return const AsyncLoading<List<ProductModel>>();
  }

  return filterResult?.when(
        data: (_) => AsyncData(presentResults(pageState.items)),
        // Keep showing current items (optimistic / previous) instead of shimmer.
        loading: () => hasVisibleItems
            ? AsyncData(presentResults(pageState.items))
            : const AsyncLoading<List<ProductModel>>(),
        error: (error, stackTrace) => hasVisibleItems
            ? AsyncData(presentResults(pageState.items))
            : AsyncError<List<ProductModel>>(error, stackTrace),
      ) ??
      AsyncData(presentResults(pageState.items));
});

bool _matchesProductSearch(ProductModel product, String query) {
  if (query.isEmpty) return true;

  bool matches(String value) => value.trim().toLowerCase().contains(query);

  return matches(product.name) ||
      matches(product.category) ||
      matches(product.subCategory) ||
      product.tags.any(matches) ||
      matches(product.preparation) ||
      matches(product.regionality);
}

// =============================================================================
// PAGINATED PRODUCTS (menu infinite-scroll / load-more)
// =============================================================================

class ProductsPageState {
  final List<ProductModel> items;
  final int page;
  final bool hasMore;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final bool isFromCache;

  const ProductsPageState({
    this.items = const [],
    this.page = -1,
    this.hasMore = true,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.isFromCache = false,
  });

  ProductsPageState copyWith({
    List<ProductModel>? items,
    int? page,
    bool? hasMore,
    bool? isLoading,
    bool? isLoadingMore,
    String? error,
    bool clearError = false,
    bool? isFromCache,
  }) {
    return ProductsPageState(
      items: items ?? this.items,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: clearError ? null : (error ?? this.error),
      isFromCache: isFromCache ?? this.isFromCache,
    );
  }
}

ProductsPageState _restoreCachedMenuState(CacheService cache) {
  try {
    final payload = cache.getPayload(CacheKeys.menuPaginationState);
    if (payload is! Map) return const ProductsPageState();
    final rawItems = payload['items'];
    if (rawItems is! List) return const ProductsPageState();
    final items = rawItems
        .whereType<Map>()
        .map((item) => ProductModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
    final page = payload['page'];
    final hasMore = payload['hasMore'];
    return ProductsPageState(
      items: items,
      page: page is int ? page : -1,
      hasMore: hasMore is bool ? hasMore : true,
      isFromCache: items.isNotEmpty,
    );
  } catch (_) {
    return const ProductsPageState();
  }
}

class ProductsPaginationController extends StateNotifier<ProductsPageState> {
  ProductsPaginationController(
    this._service, {
    CacheService? cache,
  })  : _cache = cache ?? CacheService.instance,
        super(_restoreCachedMenuState(cache ?? CacheService.instance)) {
    loadInitial();
  }

  final ProductService _service;
  final CacheService _cache;
  static const pageSize = ProductService.defaultPageSize;
  List<String>? _filterIds;
  String? _filterType;
  String? _filterValue;
  String? _sortOrder;
  int _loadGeneration = 0;

  @override
  void dispose() {
    _loadGeneration++;
    super.dispose();
  }

  /// Paint [items] immediately with no Firestore/CF call (optimistic filter).
  void seedLocal({
    required List<ProductModel> items,
    required List<String> filterIds,
    required String filterType,
    required String? filterValue,
    required String sortOrder,
  }) {
    _loadGeneration++; // cancel any in-flight loadInitial/loadMore
    _filterIds = filterIds;
    _filterType = filterType;
    _filterValue = filterValue;
    _sortOrder = sortOrder;
    state = ProductsPageState(
      items: List<ProductModel>.of(items),
      page: 0,
      hasMore: false,
      isLoading: false,
      isLoadingMore: false,
      isFromCache: true,
    );
  }

  Future<void> loadInitial({
    bool forceRefresh = false,
    bool preserveItems = true,
    List<String>? filterIds,
    String? filterType,
    String? filterValue,
    String? sortOrder,
  }) async {
    final generation = ++_loadGeneration;
    final filterChanged = (_filterIds == null) != (filterIds == null) ||
        (filterIds != null &&
            (_filterType != filterType ||
                _filterValue != filterValue ||
                _sortOrder != sortOrder));
    final preserveItemsForLoad = preserveItems &&
        !filterChanged &&
        state.items.isNotEmpty &&
        filterIds == null;
    final previousItems = state.items;
    final previousPage = state.page;
    final previousHasMore = state.hasMore;
    _filterIds = filterIds;
    _filterType = filterIds == null ? null : filterType;
    _filterValue = filterIds == null ? null : filterValue;
    _sortOrder = filterIds == null ? null : sortOrder;
    // state = state.copyWith(
    //   items: preserveItemsForLoad || (!filterChanged && preserveItems)
    //       ? state.items
    //       : const [],
    //   page: filterChanged ? -1 : state.page,
    //   hasMore: filterChanged ? true : state.hasMore,
    //   isLoading: true,
    //   clearError: true,
    //   isFromCache: filterChanged ? false : state.isFromCache,
    // );

    final keepPainted = state.items.isNotEmpty;
    state = state.copyWith(
      items: keepPainted
          ? state.items
          : (preserveItemsForLoad || (!filterChanged && preserveItems)
              ? state.items
              : const []),
      page: filterChanged ? -1 : state.page,
      hasMore: filterChanged ? true : state.hasMore,
      isLoading: true,
      clearError: true,
      isFromCache: filterChanged ? false : state.isFromCache,
    );
    try {
      final result = await _fetchPage(0, forceRefresh: forceRefresh);
      if (generation != _loadGeneration) return;
      if (preserveItemsForLoad) {
        final existingIds = previousItems.map((p) => p.id).toSet();
        final merged = [
          ...result.items.where((p) => !existingIds.contains(p.id)),
          ...previousItems,
        ];
        state = ProductsPageState(
          items: merged,
          page: previousPage >= 0 ? previousPage : 0,
          hasMore: previousHasMore,
          isLoading: false,
          isFromCache: result.isFromCache,
        );
      } else {
        state = ProductsPageState(
          items: result.items,
          page: 0,
          hasMore: result.hasMore,
          isLoading: false,
          isFromCache: result.isFromCache,
        );
      }
      await _persistUnfilteredState();
    } catch (e) {
      if (generation != _loadGeneration) return;
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoadingMore || state.isLoading) return;
    final generation = _loadGeneration;
    state = state.copyWith(isLoadingMore: true, clearError: true);
    final nextPage = state.page + 1;
    try {
      final result = await _fetchPage(nextPage);
      if (generation != _loadGeneration) return;
      // Deduplicate by id when merging pages.
      final existingIds = state.items.map((p) => p.id).toSet();
      final merged = [
        ...state.items,
        ...result.items.where((p) => !existingIds.contains(p.id)),
      ];
      state = state.copyWith(
        items: merged,
        page: nextPage,
        hasMore: result.hasMore,
        isLoadingMore: false,
        isFromCache: result.isFromCache,
      );
      await _persistUnfilteredState();
    } catch (e) {
      if (generation != _loadGeneration) return;
      state = state.copyWith(isLoadingMore: false, error: e.toString());
    }
  }

  Future<void> loadAll() async {
    while (state.hasMore &&
        !state.isLoading &&
        !state.isLoadingMore &&
        state.error == null) {
      final currentPage = state.page;
      await loadMore();
      if (state.error != null || state.page <= currentPage) return;
    }
  }

  Future<void> _persistUnfilteredState() async {
    if (_filterIds != null) return;
    try {
      await _cache.put(
        CacheKeys.menuPaginationState,
        {
          'items': state.items
              .map((product) => product.toJson()..['id'] = product.id)
              .toList(),
          'page': state.page,
          'hasMore': state.hasMore,
        },
      );
    } catch (_) {
      // Cache writes must not affect menu rendering.
    }
  }

  Future<void> refresh({bool forceRefresh = true}) => loadInitial(
        forceRefresh: forceRefresh,
        filterIds: _filterIds,
        filterType: _filterType,
        filterValue: _filterValue,
        sortOrder: _sortOrder,
      );

  Future<PaginatedResult<ProductModel>> _fetchPage(
    int page, {
    bool forceRefresh = false,
  }) {
    final filterIds = _filterIds;
    if (filterIds == null) {
      return _service.fetchProductsPage(
        page: page,
        pageSize: pageSize,
        forceRefresh: forceRefresh,
      );
    }

    return _service.fetchFilteredProductsPage(
      itemIds: filterIds,
      filterType: _filterType!,
      filterValue: _filterValue,
      sortOrder: _sortOrder!,
      page: page,
      pageSize: pageSize,
      forceRefresh: forceRefresh,
    );
  }
}

final productsPaginationProvider =
    StateNotifierProvider<ProductsPaginationController, ProductsPageState>(
  (ref) => ProductsPaginationController(
    ref.watch(productServiceProvider),
    cache: CacheService.instance,
  ),
);

/// Instant client-side filter used only to paint the first frame while the
/// server `filterMenuItems` callable returns the authoritative ID list.
List<ProductModel> localFilterProducts({
  required List<ProductModel> source,
  required String filterType,
  required String? filterValue,
  required String sortOrder,
}) {
  final value = filterValue?.trim().toLowerCase() ?? '';
  var list = source.where((p) {
    if (!p.isAvailable || p.isConfiguredExtra || p.isDip) return false;
    if (value.isEmpty) return true;
    switch (filterType) {
      case 'category':
        return p.category.trim().toLowerCase() == value ||
            p.subCategory.trim().toLowerCase() == value;
      case 'regionality':
        return p.regionality.trim().toLowerCase() == value;
      case 'tag':
        return p.tags.any((t) => t.trim().toLowerCase() == value);
      case 'preparation':
        return p.preparation.trim().toLowerCase() == value;
      default:
        return true;
    }
  }).toList();

  switch (sortOrder) {
    case 'priceLowToHigh':
      list.sort((a, b) => a.displayPrice.compareTo(b.displayPrice));
      break;
    case 'priceHighToLow':
      list.sort((a, b) => b.displayPrice.compareTo(a.displayPrice));
      break;
    default:
      list.sort((a, b) {
        final byOrder = a.sortOrder.compareTo(b.sortOrder);
        return byOrder != 0
            ? byOrder
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
  }
  return list;
}

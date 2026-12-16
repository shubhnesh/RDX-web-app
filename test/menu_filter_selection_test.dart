import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:rdx_app/models/address_model.dart';
import 'package:rdx_app/models/cart_item_model.dart';
import 'package:rdx_app/models/category_model.dart';
import 'package:rdx_app/models/menu_item_model.dart';
import 'package:rdx_app/models/preparation_model.dart';
import 'package:rdx_app/models/reward_models.dart';
import 'package:rdx_app/core/cache/paginated_result.dart';
import 'package:rdx_app/providers/address_provider.dart';
import 'package:rdx_app/providers/cart_provider.dart';
import 'package:rdx_app/providers/category_provider.dart';
import 'package:rdx_app/providers/filter_provider.dart';
import 'package:rdx_app/providers/notification_provider.dart';
import 'package:rdx_app/providers/offer_provider.dart';
import 'package:rdx_app/providers/product_provider.dart';
import 'package:rdx_app/providers/reward_provider.dart';
import 'package:rdx_app/screens/menu/menu_screen.dart';
import 'package:rdx_app/services/address_service.dart';
import 'package:rdx_app/services/cart_service.dart';
import 'package:rdx_app/services/product_service.dart';
import 'package:rdx_app/widgets/filter_chip.dart';
import 'package:rdx_app/widgets/screen_loading_shimmers.dart';
import 'package:rdx_app/widgets/shimmer_skeleton.dart';

void main() {
  test('Home category browse filters menu products by category or subcategory',
      () async {
    final container = ProviderContainer(
      overrides: [
        productServiceProvider.overrideWith(
          (ref) => _BrowseProductService(),
        ),
      ],
    );
    addTearDown(container.dispose);

    container.read(menuProvider.notifier).state = 'Shakes';
    await container.read(productsPaginationProvider.notifier).loadInitial();

    expect(
      container
          .read(menuProductsProvider)
          .asData!
          .value
          .map((product) => product.id)
          .toList(),
      ['shake'],
    );

    container.read(menuProvider.notifier).state = 'Combos';
    expect(
      container
          .read(menuProductsProvider)
          .asData!
          .value
          .map((product) => product.id)
          .toList(),
      ['combo'],
    );
  });

  test('category filters include main categories but omit side categories',
      () async {
    final container = ProviderContainer(
      overrides: [
        categoriesProvider.overrideWith(
          (ref) => Stream.value([
            CategoryModel.fromMap({
              'id': 'main-category',
              'name': 'Main Dish',
              'menu_type': 'main',
            }),
            CategoryModel.fromMap({
              'id': 'side-category',
              'name': 'Side Dish',
              'menu_type': 'side',
            }),
            CategoryModel.fromMap({
              'id': 'dips',
              'name': 'Dips',
              'menu_type': 'main',
            }),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(categoriesProvider.future);

    expect(
      container.read(filterValueOptionsProvider).asData?.value,
      ['Main Dish'],
    );
    expect(
      CategoryModel.fromMap({
        'id': 'side-category',
        'name': 'Side Dish',
        'menu_type': 'side',
      }).toFirestore()['menu_type'],
      'side',
    );
  });

  testWidgets('menu loading placeholders show four cards and four filter tags',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              MenuFilterLoadingShimmer(),
              Expanded(child: MenuCatalogLoadingShimmer()),
            ],
          ),
        ),
      ),
    );

    expect(
      find.descendant(
        of: find.byType(MenuFilterLoadingShimmer),
        matching: find.byType(ShimmerBox),
      ),
      findsNWidgets(4),
    );
    final grid = tester.widget<GridView>(find.byType(GridView));
    expect(grid.childrenDelegate.estimatedChildCount, 4);
    final catalogShimmerScrollViews = tester.widgetList<SingleChildScrollView>(
      find.descendant(
        of: find.byType(MenuCatalogLoadingShimmer),
        matching: find.byType(SingleChildScrollView),
      ),
    );
    expect(
      catalogShimmerScrollViews.map((scrollView) => scrollView.physics),
      everyElement(isA<NeverScrollableScrollPhysics>()),
    );
  });

  testWidgets('Home browse request activates its category filter in Menu',
      (tester) async {
    final products = [
      MenuItemModel.fromJson({
        'id': 'shake',
        'name': 'Berry Shake',
        'category': 'Beverages',
        'sub_category': 'Shakes',
      }),
      MenuItemModel.fromJson({
        'id': 'combo',
        'name': 'Lunch Combo',
        'category': 'Combos',
      }),
      MenuItemModel.fromJson({
        'id': 'other',
        'name': 'Iced Tea',
        'category': 'Beverages',
      }),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cartControllerProvider.overrideWith(
            (ref) => CartController(_TestCartService()),
          ),
          productsProvider.overrideWith((ref) => Stream.value(products)),
          categoriesProvider.overrideWith(
            (ref) => Stream.value([
              const CategoryModel(id: 'beverages', name: 'Beverages'),
              const CategoryModel(id: 'combos', name: 'Combos'),
            ]),
          ),
          preparationsProvider.overrideWith(
            (ref) => Stream.value(const <PreparationModel>[]),
          ),
          addressControllerProvider.overrideWith(
            (ref) => AddressController(_TestAddressService()),
          ),
          rewardWalletProvider(0).overrideWith(
            (ref) => Stream.value(
              const RewardWallet(
                enabled: true,
                balance: 0,
                totalEarned: 0,
                totalRedeemed: 0,
                maxRedeemableForOrder: 0,
                pointsToRupee: 1,
              ),
            ),
          ),
          serverCartOfferProgressProvider.overrideWith((ref) async => null),
          cartProgressOfferProvider.overrideWith((ref) => null),
          productServiceProvider.overrideWith(
            (ref) => _BrowseProductService(),
          ),
          notificationCurrentUserIdProvider.overrideWith((ref) => null),
          customerNotificationsProvider.overrideWith(
            (ref) => Stream.value(const []),
          ),
        ],
        child: const MaterialApp(
          home: Material(child: MenuScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final container =
        ProviderScope.containerOf(tester.element(find.byType(MenuScreen)));
    container.read(menuProvider.notifier).state = 'Shakes';
    container.read(selectedFilterTypeProvider.notifier).state =
        MenuFilterType.category;
    container.read(selectedFilterValueProvider.notifier).state = null;
    container.read(menuFilterResultProvider.notifier).state = null;
    container.read(menuBrowseRequestProvider.notifier).state++;

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final shakesChip = tester.widget<AppFilterChip>(
      find.widgetWithText(AppFilterChip, 'Shakes'),
    );
    expect(shakesChip.isSelected, isTrue);
    expect(find.text('Berry Shake'), findsOneWidget);
    expect(find.text('Lunch Combo'), findsNothing);
    expect(find.text('Iced Tea'), findsNothing);
  });

  testWidgets('selects a category while its filtered results are loading',
      (tester) async {
    final filterResult = Completer<List<String>>();
    final product = MenuItemModel.fromJson({
      'id': 'drink-1',
      'name': 'Lemonade',
      'category': 'Beverage',
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          productsProvider.overrideWith(
            (ref) => Stream.value([product]),
          ),
          categoriesProvider.overrideWith(
            (ref) => Stream.value([
              const CategoryModel(id: 'beverage', name: 'Beverage'),
            ]),
          ),
          preparationsProvider.overrideWith(
            (ref) => Stream.value(const <PreparationModel>[]),
          ),
          addressControllerProvider.overrideWith(
            (ref) => AddressController(_TestAddressService()),
          ),
          rewardWalletProvider(0).overrideWith(
            (ref) => Stream.value(
              const RewardWallet(
                enabled: true,
                balance: 0,
                totalEarned: 0,
                totalRedeemed: 0,
                maxRedeemableForOrder: 0,
                pointsToRupee: 1,
              ),
            ),
          ),
          serverCartOfferProgressProvider.overrideWith((ref) async => null),
          cartProgressOfferProvider.overrideWith((ref) => null),
          productServiceProvider.overrideWith(
            (ref) => _PendingFilterProductService(filterResult.future),
          ),
          menuFilterResultProvider.overrideWith(
            (ref) => const AsyncLoading<List<String>>(),
          ),
          notificationCurrentUserIdProvider.overrideWith((ref) => null),
          customerNotificationsProvider.overrideWith(
            (ref) => Stream.value(const []),
          ),
        ],
        child: const MaterialApp(
          home: Material(child: MenuScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.widgetWithText(AppFilterChip, 'Beverage'));
    await tester.pump();

    final beverageChip = tester
        .widget<AppFilterChip>(find.widgetWithText(AppFilterChip, 'Beverage'));
    expect(beverageChip.isSelected, isTrue);
    expect(find.byType(MenuCatalogLoadingShimmer), findsOneWidget);

    filterResult.complete([]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      tester
          .widget<AppFilterChip>(
            find.widgetWithText(AppFilterChip, 'Beverage'),
          )
          .isSelected,
      isTrue,
    );
  });
}

class _BrowseProductService implements ProductService {
  @override
  Future<PaginatedResult<MenuItemModel>> fetchProductsPage({
    int page = 0,
    int pageSize = ProductService.defaultPageSize,
    bool forceRefresh = false,
  }) async {
    return PaginatedResult(
      items: page == 0
          ? [
              MenuItemModel.fromJson({
                'id': 'shake',
                'name': 'Berry Shake',
                'category': 'Beverages',
                'sub_category': 'Shakes',
              }),
              MenuItemModel.fromJson({
                'id': 'combo',
                'name': 'Lunch Combo',
                'category': 'Combos',
              }),
              MenuItemModel.fromJson({
                'id': 'other',
                'name': 'Iced Tea',
                'category': 'Beverages',
              }),
            ]
          : const [],
      page: page,
      pageSize: pageSize,
      hasMore: false,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestCartService implements CartService {
  @override
  String? get currentUserId => 'test-user';

  @override
  Stream<User?> get authStateChanges => const Stream<User?>.empty();

  @override
  Future<List<CartItemModel>> fetchCart({String? userId}) async => const [];

  @override
  Future<void> saveCart(
    List<CartItemModel> items, {
    required String userId,
  }) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PendingFilterProductService implements ProductService {
  _PendingFilterProductService(this.filterResult);

  final Future<List<String>> filterResult;

  @override
  Future<PaginatedResult<MenuItemModel>> fetchProductsPage({
    int page = 0,
    int pageSize = ProductService.defaultPageSize,
    bool forceRefresh = false,
  }) async {
    return PaginatedResult<MenuItemModel>(
      items: page == 0
          ? [
              MenuItemModel.fromJson({
                'id': 'drink-1',
                'name': 'Lemonade',
                'category': 'Beverage',
              }),
            ]
          : const [],
      page: page,
      pageSize: pageSize,
      hasMore: false,
    );
  }

  @override
  Future<List<String>> filterMenuItemIds({
    required String filterType,
    required String? filterValue,
    required String sortOrder,
  }) {
    return filterResult;
  }

  @override
  Future<PaginatedResult<MenuItemModel>> fetchFilteredProductsPage({
    required List<String> itemIds,
    required String filterType,
    required String? filterValue,
    required String sortOrder,
    int page = 0,
    int pageSize = ProductService.defaultPageSize,
    bool forceRefresh = false,
  }) async {
    return PaginatedResult<MenuItemModel>(
      items: const [],
      page: page,
      pageSize: pageSize,
      hasMore: false,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestAddressService implements AddressService {
  @override
  List<AddressModel>? readCachedAddresses() => const [];

  @override
  Future<List<AddressModel>> fetchAddresses({
    bool forceRefresh = false,
  }) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

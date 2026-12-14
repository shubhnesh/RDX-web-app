import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/address_model.dart';
import 'package:rdx_app/models/category_model.dart';
import 'package:rdx_app/models/menu_item_model.dart';
import 'package:rdx_app/models/preparation_model.dart';
import 'package:rdx_app/models/reward_models.dart';
import 'package:rdx_app/core/cache/paginated_result.dart';
import 'package:rdx_app/providers/address_provider.dart';
import 'package:rdx_app/providers/category_provider.dart';
import 'package:rdx_app/providers/filter_provider.dart';
import 'package:rdx_app/providers/notification_provider.dart';
import 'package:rdx_app/providers/offer_provider.dart';
import 'package:rdx_app/providers/product_provider.dart';
import 'package:rdx_app/providers/reward_provider.dart';
import 'package:rdx_app/screens/menu/menu_screen.dart';
import 'package:rdx_app/services/address_service.dart';
import 'package:rdx_app/services/product_service.dart';
import 'package:rdx_app/widgets/filter_chip.dart';
import 'package:rdx_app/widgets/screen_loading_shimmers.dart';

void main() {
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

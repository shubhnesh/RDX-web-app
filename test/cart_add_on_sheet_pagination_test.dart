import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/core/cache/paginated_result.dart';
import 'package:rdx_app/models/cart_item_model.dart';
import 'package:rdx_app/models/menu_item_model.dart';
import 'package:rdx_app/providers/cart_provider.dart';
import 'package:rdx_app/providers/product_provider.dart';
import 'package:rdx_app/screens/cart/widgets/cart_add_on_sheet.dart';
import 'package:rdx_app/services/cart_service.dart';
import 'package:rdx_app/services/product_service.dart';

void main() {
  testWidgets('cart offer sheet loads the next cached product page on demand',
      (tester) async {
    final service = _PagedProductService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cartControllerProvider.overrideWith(
            (ref) => CartController(_EmptyCartService()),
          ),
          productServiceProvider.overrideWith((ref) => service),
        ],
        child: const MaterialApp(
          home: Scaffold(body: CartAddOnSheet()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Explore Menu'), findsOneWidget);
    expect(find.text('Shuffle'), findsOneWidget);
    expect(find.text('First page item'), findsOneWidget);
    expect(service.requestedPages, [0]);

    await tester.tap(find.text('Load more'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Second page item'), findsOneWidget);
    expect(service.requestedPages, [0, 1]);
  });
}

class _PagedProductService implements ProductService {
  final requestedPages = <int>[];

  @override
  Future<PaginatedResult<MenuItemModel>> fetchProductsPage({
    int page = 0,
    int pageSize = ProductService.defaultPageSize,
    bool forceRefresh = false,
  }) async {
    requestedPages.add(page);
    return PaginatedResult(
      items: [
        MenuItemModel.fromJson({
          'id': 'item-$page',
          'name': page == 0 ? 'First page item' : 'Second page item',
        }),
      ],
      page: page,
      pageSize: pageSize,
      hasMore: page == 0,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _EmptyCartService implements CartService {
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

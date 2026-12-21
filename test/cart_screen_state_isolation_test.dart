import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/cart_item_model.dart';
import 'package:rdx_app/models/cart_offer_progress.dart';
import 'package:rdx_app/models/product_model.dart';
import 'package:rdx_app/providers/cart_provider.dart';
import 'package:rdx_app/providers/category_provider.dart';
import 'package:rdx_app/providers/offer_provider.dart';
import 'package:rdx_app/providers/product_provider.dart';
import 'package:rdx_app/screens/cart/cart_screen.dart';
import 'package:rdx_app/services/cart_offer_progress_service.dart';
import 'package:rdx_app/services/cart_service.dart';

void main() {
  testWidgets('cart screen updates its scoped summary after quantity changes',
      (tester) async {
    tester.view.physicalSize = const Size(500, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final product = ProductModel.fromJson({
      'id': 'cart-test-product',
      'name': 'Cart test item',
      'price': 10,
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cartControllerProvider.overrideWith(
            (ref) => CartController(
              _TestCartService([
                CartItemModel(product: product, unitPrice: 10),
              ]),
            ),
          ),
          productsProvider.overrideWith(
            (ref) => Stream.value(const <ProductModel>[]),
          ),
          categoriesProvider.overrideWith(
            (ref) => Stream.value(const []),
          ),
          serverCartOfferProgressProvider.overrideWith((ref) async => null),
          cartProgressOfferProvider.overrideWith((ref) => null),
          cartOfferProgressServiceProvider.overrideWith(
            (ref) => _TestCartOfferProgressService(),
          ),
        ],
        child: const MaterialApp(home: CartScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cart test item'), findsOneWidget);
    expect(find.text('₹10'), findsNWidgets(2));
    expect(find.text('1 item'), findsOneWidget);

    await tester.tap(find.byTooltip('Increase quantity'));
    await tester.pumpAndSettle();

    expect(find.text('₹20'), findsOneWidget);
    expect(find.text('1 item'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _TestCartService implements CartService {
  _TestCartService(this.items);

  final List<CartItemModel> items;

  @override
  String? get currentUserId => 'cart-screen-test-user';

  @override
  Stream<User?> get authStateChanges => const Stream<User?>.empty();

  @override
  Future<List<CartItemModel>> fetchCart({String? userId}) async => items;

  @override
  Future<void> saveCart(
    List<CartItemModel> items, {
    required String userId,
  }) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestCartOfferProgressService implements CartOfferProgressService {
  @override
  ({bool isFresh, CartOfferProgress? progress}) readFreshProgress(
    List<CartItemModel> cart,
  ) =>
      (isFresh: false, progress: null);

  @override
  Future<CartOfferProgress?> fetchProgress(List<CartItemModel> cart) async =>
      null;

  @override
  Future<void> invalidateProgress(List<CartItemModel> cart) async {}
}

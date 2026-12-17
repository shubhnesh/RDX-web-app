import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rdx_app/models/cart_item_model.dart';
import 'package:rdx_app/models/offer_model.dart';
import 'package:rdx_app/models/product_model.dart';
import 'package:rdx_app/providers/cart_provider.dart';
import 'package:rdx_app/providers/coupon_provider.dart';
import 'package:rdx_app/providers/offer_provider.dart';
import 'package:rdx_app/providers/product_provider.dart';
import 'package:rdx_app/screens/coupons/coupons_tab.dart';
import 'package:rdx_app/services/cart_service.dart';

void main() {
  testWidgets('back closes Promotions directly from the Offers tab',
      (tester) async {
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/coupons'),
              child: const Text('Open promotions'),
            ),
          ),
        ),
        GoRoute(
          path: '/coupons',
          builder: (context, state) => const CouponsTab(),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cartControllerProvider.overrideWith(
            (ref) => CartController(_EmptyCartService()),
          ),
          couponsProvider.overrideWith(
            (ref) => Stream.value(
              const ActiveCouponsSnapshot(
                coupons: [],
                isFromCache: false,
              ),
            ),
          ),
          offersProvider.overrideWith(
            (ref) => Stream.value(
              const ActiveOffersSnapshot(
                offers: [],
                isFromCache: false,
              ),
            ),
          ),
          productsProvider.overrideWith(
            (ref) => Stream<List<ProductModel>>.value(const []),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open promotions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Offers'));
    await tester.pumpAndSettle();

    expect(find.text('Available promotions'), findsOneWidget);
    expect(find.text('No active offers available'), findsOneWidget);
    final emptyCardRect =
        tester.getRect(find.byKey(const ValueKey('empty-promotions-card')));
    expect(emptyCardRect.height, lessThan(300));
    expect(emptyCardRect.width, greaterThan(700));
    expect(emptyCardRect.left, greaterThanOrEqualTo(5));
    expect(emptyCardRect.right, lessThan(795));

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(find.text('Open promotions'), findsOneWidget);
    expect(find.text('Coupons & Offers'), findsNothing);
    router.dispose();
  });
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

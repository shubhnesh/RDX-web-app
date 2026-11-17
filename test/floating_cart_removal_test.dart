import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/cart_item_model.dart';
import 'package:rdx_app/models/product_model.dart';
import 'package:rdx_app/providers/cart_provider.dart';
import 'package:rdx_app/services/cart_service.dart';
import 'package:rdx_app/screens/cart/widgets/floating_cart.dart';

class _MemoryCartService implements CartService {
  _MemoryCartService(this.savedItems);

  List<CartItemModel> savedItems;

  @override
  String? get currentUserId => 'test-user';

  @override
  Stream<User?> get authStateChanges => const Stream<User?>.empty();

  @override
  Future<List<CartItemModel>> fetchCart({String? userId}) async =>
      List<CartItemModel>.of(savedItems);

  @override
  Future<void> saveCart(
    List<CartItemModel> items, {
    required String userId,
  }) async {
    savedItems = List<CartItemModel>.of(items);
  }
}

class _CartSheetHarness extends ConsumerWidget {
  const _CartSheetHarness();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemCount = ref.watch(cartControllerProvider).length;
    return Scaffold(
      body: Column(
        children: [
          Text('Items: $itemCount'),
          TextButton(
            onPressed: () => FloatingCart.showCartSheet(context, ref),
            child: const Text('Open cart'),
          ),
        ],
      ),
    );
  }
}

CartItemModel _cartItem(String id) {
  return CartItemModel(
    product: ProductModel(
      id: id,
      name: id,
      description: '',
      price: 10,
    ),
  );
}

void main() {
  testWidgets('removing the final floating-cart item closes the sheet',
      (tester) async {
    final firstItem = _cartItem('First item');
    final lastItem = _cartItem('Last item');
    final service = _MemoryCartService([firstItem, lastItem]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [cartServiceProvider.overrideWithValue(service)],
        child: const MaterialApp(home: _CartSheetHarness()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open cart'));
    await tester.pumpAndSettle();
    expect(find.text('First item'), findsOneWidget);
    expect(find.text('Last item'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove item').first);
    await tester.pumpAndSettle();
    expect(find.byType(CartSheet), findsOneWidget);
    expect(find.text('First item'), findsNothing);
    expect(service.savedItems, [lastItem]);

    await tester.tap(find.byTooltip('Remove item'));
    await tester.pumpAndSettle();
    expect(find.byType(CartSheet), findsNothing);
    expect(service.savedItems, isEmpty);
  });
}

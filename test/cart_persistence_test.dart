import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/cart_item_model.dart';
import 'package:rdx_app/models/product_model.dart';
import 'package:rdx_app/providers/cart_provider.dart';
import 'package:rdx_app/services/cart_service.dart';

class _MemoryCartService implements CartService {
  _MemoryCartService(this.savedItems);

  List<CartItemModel> savedItems;
  Completer<void>? nextSaveGate;
  Completer<void>? saveStarted;
  Completer<void>? nextFetchGate;
  Completer<void>? fetchStarted;
  Object? fetchFailure;

  @override
  String? get currentUserId => 'test-user';

  @override
  Stream<User?> get authStateChanges => const Stream<User?>.empty();

  @override
  Future<List<CartItemModel>> fetchCart({String? userId}) async {
    if (fetchStarted?.isCompleted == false) fetchStarted!.complete();
    if (fetchFailure != null) throw fetchFailure!;
    final gate = nextFetchGate;
    if (gate != null) {
      nextFetchGate = null;
      await gate.future;
    }
    return List<CartItemModel>.of(savedItems);
  }

  @override
  Future<void> saveCart(
    List<CartItemModel> items, {
    required String userId,
  }) async {
    final gate = nextSaveGate;
    if (gate != null) {
      nextSaveGate = null;
      saveStarted?.complete();
      await gate.future;
    }
    savedItems = List<CartItemModel>.of(items);
  }
}

CartItemModel _item(String id) {
  final product = ProductModel(
    id: id,
    name: id,
    description: '',
    price: 10,
  );
  return CartItemModel(product: product);
}

void main() {
  test('adding while the initial cart load is pending persists after load',
      () async {
    final service = _MemoryCartService([]);
    final gate = Completer<void>();
    final fetchStarted = Completer<void>();
    service
      ..nextFetchGate = gate
      ..fetchStarted = fetchStarted;
    final controller = CartController(service);

    await fetchStarted.future;
    final item = _item('added-during-load');
    final add = controller.addProduct(item.product);
    expect(controller.state, isEmpty);

    gate.complete();
    await add;

    expect(controller.state.map((entry) => entry.lineKey), [item.lineKey]);
    expect(service.savedItems.map((entry) => entry.lineKey), [item.lineKey]);
    controller.dispose();
  });

  test('cart removals and clears persist after queued writes finish', () async {
    final originalItem = _item('original');
    final addedItem = _item('added');
    final service = _MemoryCartService([originalItem]);
    final controller = CartController(service);

    await controller.refreshFromBackend(latestProducts: const []);
    await controller.persistCurrentCart();

    final gate = Completer<void>();
    final saveStarted = Completer<void>();
    service
      ..nextSaveGate = gate
      ..saveStarted = saveStarted;

    controller.addProduct(addedItem.product);
    await saveStarted.future;
    final removal = controller.removeProduct(originalItem.lineKey);
    gate.complete();
    await removal;

    expect(
      service.savedItems.map((item) => item.lineKey),
      [addedItem.lineKey],
    );

    await controller.clear();
    expect(service.savedItems, isEmpty);
    controller.dispose();
  });

  test('removing a base item also removes its linked extras', () async {
    final base = _item('momo');
    final extra = CartItemModel(
      product: ProductModel(
        id: 'sauce',
        name: 'Sauce',
        description: '',
        price: 5,
      ),
      extraForProductId: base.product.id,
    );
    final service = _MemoryCartService([base, extra]);
    final controller = CartController(service);

    await controller.refreshFromBackend(latestProducts: const []);
    await controller.removeProduct(base.lineKey);

    expect(controller.state, isEmpty);
    expect(service.savedItems, isEmpty);
    controller.dispose();
  });

  test('exposes cart load failures so checkout can show a full-screen error',
      () async {
    final service = _MemoryCartService([])
      ..fetchFailure = StateError('cart unavailable')
      ..fetchStarted = Completer<void>();
    final controller = CartController(service);

    await service.fetchStarted!.future;
    await Future<void>.delayed(Duration.zero);

    expect(controller.loadFailure?.error, isA<StateError>());
    expect(controller.isHydrated, isFalse);
    controller.dispose();
  });
}

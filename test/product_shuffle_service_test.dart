import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/services/product_shuffle_service.dart';

void main() {
  test('shuffle changes the leading item from the current order', () {
    final service = ProductShuffleService(random: Random(1));
    const products = ['first', 'second', 'third'];

    final shuffled = service.shuffle(
      products,
      previousOrder: products,
    );

    expect(shuffled.toSet(), products.toSet());
    expect(shuffled.first, isNot(products.first));
  });
}

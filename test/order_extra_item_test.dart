import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/order_model.dart';

void main() {
  test('parses and serializes server-confirmed extra details', () {
    final item = OrderItemModel.fromJson({
      'name': 'Chutney',
      'quantity': 1,
      'price': 15,
      'is_extra': true,
      'extra_for_product_name': 'Steamed Momo',
      'extra_scope': 'subcategory',
    });

    expect(item.isExtra, isTrue);
    expect(item.extraFor, 'Steamed Momo');
    expect(item.toJson()['is_extra'], isTrue);
    expect(item.toJson()['extra_for_product_name'], 'Steamed Momo');
  });
}

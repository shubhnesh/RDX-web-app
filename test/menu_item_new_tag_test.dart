import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/menu_item_model.dart';

void main() {
  test('recognizes the New tag without case or whitespace sensitivity', () {
    final item = MenuItemModel.fromJson({
      'id': 'new-item',
      'tags': ['Popular', '  nEw  '],
    });

    expect(item.isTaggedNew, isTrue);
  });

  test('does not treat other tags as New', () {
    final item = MenuItemModel.fromJson({
      'id': 'popular-item',
      'tags': ['Popular', 'Bestseller'],
    });

    expect(item.isTaggedNew, isFalse);
  });
}

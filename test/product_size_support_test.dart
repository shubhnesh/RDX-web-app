import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/cart_item_model.dart';
import 'package:rdx_app/models/order_model.dart';
import 'package:rdx_app/models/product_model.dart';

void main() {
  group('Product sizes', () {
    test('identifies dips by category even when they have no image', () {
      final dip = ProductModel.fromJson({
        'id': 'garlic-dip',
        'name': 'Garlic Dip',
        'category': ' Dips ',
        'price': 10,
      });
      final regularItem = ProductModel.fromJson({
        'id': 'dip-momo',
        'name': 'Dip Momo',
        'category': 'Momos',
        'price': 80,
      });

      expect(dip.imageUrl, isEmpty);
      expect(dip.isDip, isTrue);
      expect(regularItem.isDip, isFalse);
    });

    test('parses admin size shape and uses the cheapest display price', () {
      final product = ProductModel.fromJson({
        'id': 'biryani',
        'name': 'Chicken Biryani',
        'price': 120,
        'sizes': [
          {'name': 'Small', 'price': 120},
          {'name': 'Medium', 'price': 160},
          {'name': 'Large', 'price': 200},
        ],
      });

      expect(product.hasSizes, isTrue);
      expect(product.displayPrice, 120);
      expect(product.priceForSize('Large'), 200);
      expect(product.priceForSize('Unknown'), 120);
      expect(product.toJson()['sizes'], hasLength(3));
    });

    test('keeps unsized product price behavior', () {
      final product = ProductModel.fromJson({
        'id': 'tea',
        'name': 'Tea',
        'price': 25,
      });

      expect(product.hasSizes, isFalse);
      expect(product.displayPrice, 25);
      expect(product.priceForSize(null), 25);
    });
  });

  group('Product image gallery', () {
    test('parses up to three admin gallery images and serializes them', () {
      final product = ProductModel.fromJson({
        'id': 'gallery-item',
        'name': 'Gallery Item',
        'description': '',
        'image': 'https://example.com/legacy.jpg',
        'images': [
          ' https://example.com/one.jpg ',
          '',
          'https://example.com/two.jpg',
          'https://example.com/three.jpg',
          'https://example.com/four.jpg',
        ],
      });

      expect(
        product.galleryImages,
        [
          'https://example.com/one.jpg',
          'https://example.com/two.jpg',
          'https://example.com/three.jpg',
        ],
      );
      expect(product.imageUrl, 'https://example.com/one.jpg');
      expect(product.toJson()['images'], product.galleryImages);
    });

    test('uses the legacy image field when no gallery is stored', () {
      final product = ProductModel.fromJson({
        'id': 'legacy-item',
        'name': 'Legacy Item',
        'description': '',
        'image': 'https://example.com/legacy.jpg',
      });

      expect(product.galleryImages, ['https://example.com/legacy.jpg']);
    });
  });

  test('cart and order lines retain selected size and locked unit price', () {
    final product = ProductModel.fromJson({
      'id': 'biryani',
      'name': 'Chicken Biryani',
      'price': 120,
      'sizes': [
        {'name': 'Small', 'price': 120},
        {'name': 'Large', 'price': 200},
      ],
    });
    final cartItem = CartItemModel(
      product: product,
      selectedSize: 'Large',
      unitPrice: 200,
      quantity: 2,
    );
    final smallCartItem = CartItemModel(
      product: product,
      selectedSize: 'Small',
      unitPrice: 120,
    );
    final restoredCartItem = CartItemModel.fromMap(cartItem.toMap());
    final orderItem = OrderItemModel.fromJson({
      'name': 'Chicken Biryani',
      'quantity': 2,
      'price': 200,
      'size': 'Large',
    });

    expect(cartItem.lineKey, 'biryani__Large');
    expect(smallCartItem.lineKey, 'biryani__Small');
    expect(smallCartItem.lineKey, isNot(cartItem.lineKey));
    expect(cartItem.total, 400);
    expect(restoredCartItem.selectedSize, 'Large');
    expect(restoredCartItem.unitPrice, 200);
    expect(orderItem.size, 'Large');
    expect(orderItem.toJson()['size'], 'Large');
  });
}

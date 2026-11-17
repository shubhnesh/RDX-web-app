import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/cart_item_model.dart';
import 'package:rdx_app/models/category_model.dart';
import 'package:rdx_app/models/product_model.dart';
import 'package:rdx_app/screens/cart/served_with_products.dart';

void main() {
  test('reads and serializes served-with product references', () {
    final product = ProductModel.fromJson({
      'id': 'momo',
      'served_with': [
        'dip-1',
        {
          'product': {'product_id': 'dip-2'}
        },
        {'name': 'Mayonnaise'},
      ],
    });

    expect(product.servedWith, ['dip-1', 'dip-2', 'Mayonnaise']);
    expect(product.toFirestore()['served_with'], product.servedWith);
  });

  test('resolves unique available served-with products across cart items', () {
    final firstCartItem = CartItemModel(
      product: ProductModel(
        id: 'momo-1',
        name: 'Momo 1',
        description: '',
        servedWith: ['dip-1', 'Mayonnaise'],
      ),
    );
    final secondCartItem = CartItemModel(
      product: ProductModel(
        id: 'momo-2',
        name: 'Momo 2',
        description: '',
        servedWith: ['dip-1', 'red-chilli chutney', 'dip-3'],
      ),
    );
    final extras = [
      ProductModel(
        id: 'dip-1',
        name: 'Red Chilli Chutney',
        description: '',
        price: 5,
      ),
      ProductModel(
        id: 'dip-2',
        name: 'red-chilli chutney',
        description: '',
        price: 5,
      ),
      ProductModel(
        id: 'dip-3',
        name: 'Mayonnaise',
        description: '',
        price: 5,
      ),
      ProductModel(
        id: 'dip-4',
        name: 'Unavailable',
        description: '',
        isAvailable: false,
        price: 5,
      ),
    ];

    final resolved = resolveServedWithProducts(
      cart: [firstCartItem, secondCartItem],
      availableProducts: extras,
    );

    expect(resolved.map((product) => product.id), ['dip-1', 'dip-3']);
  });

  test('uses the most specific configured extra scope for cart items', () {
    final baseProduct = ProductModel.fromJson({
      'id': 'momo',
      'name': 'Momo',
      'primary_category_id': 'momos',
      'sub_category_id': 'steamed',
    });
    final categories = [
      CategoryModel.fromMap({
        'id': 'momos',
        'name': 'Momos',
        'served_with': ['category-extra'],
        'subcategories': [
          {
            'id': 'steamed',
            'name': 'Steamed',
            'served_with': ['subcategory-extra'],
          },
        ],
      }),
    ];
    final products = [
      ProductModel(
        id: 'category-extra',
        name: 'Category extra',
        description: '',
      ),
      ProductModel(
        id: 'subcategory-extra',
        name: 'Subcategory extra',
        description: '',
      ),
      ProductModel(
        id: 'item-extra',
        name: 'Item extra',
        description: '',
      ),
    ];

    final subcategoryMatches = resolveApplicableExtras(
      cart: [CartItemModel(product: baseProduct)],
      availableProducts: products,
      categories: categories,
    );
    expect(
      subcategoryMatches.map((match) => match.product.id),
      ['subcategory-extra'],
    );
    expect(subcategoryMatches.single.scope, 'subcategory');
    expect(
      resolveConfiguredExtraProductIds(
        menuProducts: [baseProduct, ...products],
        categories: categories,
      ),
      {'subcategory-extra'},
    );

    final itemSpecificBase = baseProduct.copyWith(
      servedWith: ['item-extra'],
    );
    final itemMatches = resolveApplicableExtras(
      cart: [CartItemModel(product: itemSpecificBase)],
      availableProducts: products,
      categories: categories,
    );
    expect(itemMatches.map((match) => match.product.id), ['item-extra']);
    expect(itemMatches.single.scope, 'item');
  });

  test('uses category extras only when subcategory extras are not configured',
      () {
    final baseProduct = ProductModel.fromJson({
      'id': 'momo',
      'name': 'Momo',
      'primary_category_id': 'momos',
      'sub_category_id': 'steamed',
    });
    final matches = resolveApplicableExtras(
      cart: [CartItemModel(product: baseProduct)],
      availableProducts: [
        ProductModel(
          id: 'category-extra',
          name: 'Category extra',
          description: '',
        ),
      ],
      categories: [
        CategoryModel.fromMap({
          'id': 'momos',
          'name': 'Momos',
          'served_with': ['category-extra'],
          'subcategories': [
            {'id': 'steamed', 'name': 'Steamed'},
          ],
        }),
      ],
    );

    expect(matches.map((match) => match.product.id), ['category-extra']);
    expect(matches.single.scope, 'category');
  });

  test('serializes extra relationships in cart lines and keeps distinct keys',
      () {
    final extra = CartItemModel(
      product: ProductModel(
        id: 'sauce',
        name: 'Sauce',
        description: '',
      ),
      extraForProductId: 'momo',
    );
    final restored = CartItemModel.fromMap({
      'product_id': 'sauce',
      'name': 'Sauce',
      'quantity': 1,
      'extra_for_product_id': 'momo',
    });

    expect(extra.toMap()['extra_for_product_id'], 'momo');
    expect(extra.lineKey,
        isNot(restored.copyWith(extraForProductId: 'noodles').lineKey));
  });

  test('applies served-with category, subcategory, and item selections', () {
    final starterMomo = ProductModel.fromJson({
      'id': 'steamed-momo',
      'name': 'Steamed Momo',
      'primary_category_id': 'starters',
      'category': 'Starters',
      'sub_category_id': 'momos',
      'sub_category': 'Momos',
    });
    final starterFries = ProductModel.fromJson({
      'id': 'fries',
      'name': 'Fries',
      'primary_category_id': 'starters',
      'category': 'Starters',
      'sub_category_id': 'fries',
      'sub_category': 'Fries',
    });
    final mainMomo = ProductModel.fromJson({
      'id': 'main-momo',
      'name': 'Main Momo',
      'primary_category_id': 'mains',
      'category': 'Mains',
      'sub_category_id': 'momos',
      'sub_category': 'Momos',
    });

    ProductModel extra(Map<String, dynamic> servedWith) =>
        ProductModel.fromJson({
          'id': 'red-sauce',
          'name': 'Red Sauce',
          'category': 'Dips',
          'is_extra': true,
          'served_with': servedWith,
        });

    List<String> matchingItems(ProductModel extra) => resolveApplicableExtras(
          cart: [
            CartItemModel(product: starterMomo),
            CartItemModel(product: starterFries),
            CartItemModel(product: mainMomo),
          ],
          availableProducts: [extra],
          categories: const [],
        ).map((match) => match.forProduct.id).toList();

    final categoryExtra = extra({
      'category': 'starters',
      'subcategory': 'all',
      'items': 'all',
    });
    expect(categoryExtra.servedWithCategories, ['starters']);
    expect(categoryExtra.isConfiguredExtra, isTrue);
    expect(
      (categoryExtra.toFirestore()['served_with'] as Map)['category'],
      ['starters'],
    );
    expect(matchingItems(categoryExtra), ['steamed-momo', 'fries']);

    final subcategoryExtra = extra({
      'category': 'starters',
      'subcategory': 'momos',
      'items': 'all',
    });
    expect(matchingItems(subcategoryExtra), ['steamed-momo']);

    final itemExtra = extra({
      'category': 'starters',
      'subcategory': 'momos',
      'items': 'steamed-momo',
    });
    expect(matchingItems(itemExtra), ['steamed-momo']);
  });
}

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/menu_item_model.dart';
import 'package:rdx_app/screens/cart/widgets/food_item_card.dart';

void main() {
  testWidgets('decodes food images at their rendered dimensions',
      (tester) async {
    final product = MenuItemModel.fromJson({
      'id': 'image-card-item',
      'name': 'Soup',
      'image_url': 'https://example.com/soup.jpg',
    });

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(400, 800),
            devicePixelRatio: 2,
          ),
          child: Scaffold(
            body: SizedBox(
              width: 220,
              child: FoodItemCard(product: product),
            ),
          ),
        ),
      ),
    );

    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );
    final renderedImageSize = tester.getSize(find.byType(CachedNetworkImage));
    expect(image.memCacheWidth, (renderedImageSize.width * 2).round());
    expect(image.memCacheHeight, (renderedImageSize.height * 2).round());
  });

  testWidgets('shows the product subcategory above its name', (tester) async {
    final product = MenuItemModel.fromJson({
      'id': 'subcategory-card-item',
      'name': 'Crispy Roll',
      'category': 'Starters',
      'sub_category': 'Rolls',
      'price': 10,
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 220,
            child: FoodItemCard(product: product),
          ),
        ),
      ),
    );

    expect(find.text('Rolls'), findsOneWidget);
    expect(find.text('Starters'), findsNothing);
  });
}

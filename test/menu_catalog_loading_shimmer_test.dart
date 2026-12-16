import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/menu_item_model.dart';
import 'package:rdx_app/screens/cart/widgets/food_item_card.dart';
import 'package:rdx_app/widgets/screen_loading_shimmers.dart';

void main() {
  testWidgets('menu catalog shimmer matches card height and shows four items',
      (tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final product = MenuItemModel(
      id: 'item-1',
      name: 'Butter Chicken',
      description: 'Tomato, butter, spices',
      subCategory: 'Main Course',
      tags: const ['Chef Special', 'Popular'],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(
                width: 400,
                child: MenuCatalogLoadingShimmer(),
              ),
              SizedBox(
                key: const ValueKey('actual-menu-item-card'),
                width: 400,
                child: FoodItemCard(
                  product: product,
                  imageHeight: 155,
                  reserveTagSpace: true,
                  reserveDescriptionSpace: true,
                  contentBottomPadding: 12,
                  footerAction: const SizedBox(width: 96, height: 38),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    expect(
        find.byKey(const ValueKey('menu-catalog-shimmer-0')), findsOneWidget);
    expect(
        find.byKey(const ValueKey('menu-catalog-shimmer-1')), findsOneWidget);
    expect(
        find.byKey(const ValueKey('menu-catalog-shimmer-2')), findsOneWidget);
    expect(
        find.byKey(const ValueKey('menu-catalog-shimmer-3')), findsOneWidget);
    expect(find.byKey(const ValueKey('menu-catalog-shimmer-4')), findsNothing);

    final shimmerHeight = tester
        .getSize(find.byKey(const ValueKey('menu-catalog-shimmer-0')))
        .height;
    final cardHeight = tester
        .getSize(find.byKey(const ValueKey('actual-menu-item-card')))
        .height;
    expect(shimmerHeight, closeTo(cardHeight, 1));
  });
}

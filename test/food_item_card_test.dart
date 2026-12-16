import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/menu_item_model.dart';
import 'package:rdx_app/screens/cart/widgets/food_item_card.dart';

void main() {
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

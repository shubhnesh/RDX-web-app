import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/product_model.dart';
import 'package:rdx_app/providers/cart_provider.dart';
import 'package:rdx_app/screens/product/product_detail_screen.dart';
import 'package:rdx_app/services/cart_service.dart';

class _EmptyCartService implements CartService {
  @override
  String? get currentUserId => null;

  @override
  Stream<User?> get authStateChanges => const Stream<User?>.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('product details gallery swipes through images and indicators',
      (tester) async {
    final product = ProductModel.fromJson({
      'id': 'gallery-item',
      'name': 'Gallery Item',
      'description': 'A test product.',
      'images': [
        'https://example.com/one.jpg',
        'https://example.com/two.jpg',
        'https://example.com/three.jpg',
      ],
      'price': 10,
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cartControllerProvider.overrideWith(
            (ref) => CartController(_EmptyCartService()),
          ),
        ],
        child: MaterialApp(
          home: ProductDetailScreen(product: product),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Description'), findsOneWidget);
    expect(find.text('Ingredients'), findsNothing);
    expect(find.byKey(const Key('product-image-indicator-0')), findsOneWidget);
    expect(find.byKey(const Key('product-image-indicator-1')), findsOneWidget);
    expect(find.byKey(const Key('product-image-indicator-2')), findsOneWidget);
    final firstDividerY = tester.getTopLeft(find.byType(Divider).first).dy;
    expect(
      firstDividerY,
      greaterThan(tester.getTopLeft(find.text('₹10.00')).dy),
    );
    expect(
      firstDividerY,
      lessThan(tester.getTopLeft(find.text('Description')).dy),
    );

    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();

    final activeIndicator = tester.widget<AnimatedContainer>(
      find.byKey(const Key('product-image-indicator-1')),
    );
    final inactiveIndicator = tester.widget<AnimatedContainer>(
      find.byKey(const Key('product-image-indicator-0')),
    );
    expect(
      (activeIndicator.decoration! as BoxDecoration).color,
      Colors.white,
    );
    expect(
      (inactiveIndicator.decoration! as BoxDecoration).color,
      Colors.white.withValues(alpha: 0.55),
    );
  });

  testWidgets('hides empty details and places divider above Notes',
      (tester) async {
    final product = ProductModel.fromJson({
      'id': 'empty-details-item',
      'name': 'Empty Details Item',
      'description': '  ',
      'ingredients': [' ', ''],
      'tags': ['  ', ''],
      'price': 10,
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cartControllerProvider.overrideWith(
            (ref) => CartController(_EmptyCartService()),
          ),
        ],
        child: MaterialApp(
          home: ProductDetailScreen(product: product),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Description'), findsNothing);
    expect(find.text('Ingredients'), findsNothing);
    expect(find.byType(Wrap), findsNothing);

    final dividers = find.byType(Divider);
    expect(dividers, findsNWidgets(2));
    expect(
      tester.getTopLeft(dividers.last).dy,
      lessThan(tester.getTopLeft(find.text('Notes')).dy),
    );
  });

  testWidgets('shows non-empty menu tags immediately after the description',
      (tester) async {
    const description = 'Freshly prepared with a house-made sauce.';
    final product = ProductModel.fromJson({
      'id': 'tagged-item',
      'name': 'Tagged Item',
      'description': description,
      'tags': ['Popular', 'Chef Special', '  '],
      'price': 10,
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cartControllerProvider.overrideWith(
            (ref) => CartController(_EmptyCartService()),
          ),
        ],
        child: MaterialApp(
          home: ProductDetailScreen(product: product),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Popular'), findsOneWidget);
    expect(find.text('Chef Special'), findsOneWidget);
    expect(find.text('  '), findsNothing);
    expect(
      tester.getTopLeft(find.text('Popular')).dy,
      greaterThan(tester.getBottomLeft(find.text(description)).dy),
    );
  });

  testWidgets('updates add-on quantity without losing the selected value',
      (tester) async {
    final product = ProductModel.fromJson({
      'id': 'quantity-item',
      'name': 'Quantity Item',
      'price': 10,
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cartControllerProvider.overrideWith(
            (ref) => CartController(_EmptyCartService()),
          ),
        ],
        child: MaterialApp(
          home: ProductDetailScreen(
            product: product,
            isCartAddOn: true,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();

    expect(find.text('2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

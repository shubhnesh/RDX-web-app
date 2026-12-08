import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/cart_item_model.dart';
import 'package:rdx_app/models/offer_model.dart';
import 'package:rdx_app/models/product_model.dart';
import 'package:rdx_app/services/offer_service.dart';

void main() {
  group('offer progress and pricing', () {
    test('advances to the next higher offer at the current threshold', () {
      final offers = [
        _offer('500', 500),
        _offer('1000', 1000),
      ];
      final cart = [
        CartItemModel(
          product: ProductModel(
            id: 'meal',
            name: 'Meal',
            description: '',
            price: 500,
          ),
        ),
      ];

      final nextOffer = OfferService.nextOfferForCart(
        offers,
        cart,
        now: DateTime(2026, 1, 1),
      );

      expect(nextOffer?.id, '1000');
    });

    test('hides the offer when all active cart thresholds are met', () {
      final offers = [
        _offer('500', 500),
        _offer('1000', 1000),
      ];
      final cart = [
        CartItemModel(
          product: ProductModel(
            id: 'meal',
            name: 'Meal',
            description: '',
            price: 1000,
          ),
        ),
      ];

      final nextOffer = OfferService.nextOfferForCart(
        offers,
        cart,
        now: DateTime(2026, 1, 1),
      );

      expect(nextOffer, isNull);
    });

    test('uses eligible cart value for scoped offer thresholds', () {
      final offers = [
        OfferModel(
          id: 'scoped-200',
          title: 'Flat ₹50 OFF',
          discountType: DiscountType.flat,
          discountValue: 50,
          minOrderValue: 200,
          startDate: DateTime(2025, 1, 1),
          endDate: DateTime(2030, 1, 1),
          applicableSubCategoryId: 'noodles',
        ),
      ];
      final cart = [
        CartItemModel(
          product: ProductModel(
            id: 'burger',
            name: 'Burger',
            description: '',
            price: 450,
          ),
        ),
        CartItemModel(
          product: ProductModel(
            id: 'noodles-item',
            name: 'Noodles',
            description: '',
            subCategoryId: 'noodles',
            price: 50,
          ),
        ),
      ];

      final nextOffer = OfferService.nextOfferForCart(
        offers,
        cart,
        now: DateTime(2026, 1, 1),
      );

      expect(nextOffer?.id, 'scoped-200');
      expect(
        OfferService.determineEligibleSubtotal(
          offer: nextOffer!,
          cart: cart,
        ),
        50,
      );
    });

    test('freebie eligibility counts quantities across all cart items', () {
      final cart = [
        CartItemModel(
          product: ProductModel(
            id: 'meal',
            name: 'Meal',
            description: '',
            price: 100,
          ),
          quantity: 2,
        ),
        CartItemModel(
          product: ProductModel(
            id: 'drink',
            name: 'Drink',
            description: '',
            price: 50,
          ),
          quantity: 4,
        ),
      ];

      expect(
        OfferService.cartItemQuantity(cart),
        6,
      );
    });

    test('freebie eligibility counts quantities across different cart items',
        () {
      const offer = OfferModel(
        id: 'freebie',
        title: 'Free side',
        discountType: DiscountType.flat,
        discountValue: 0,
        qualifyingItemId: 'samosa',
        qualifyingItemQuantity: 2,
        isFreebie: true,
        freeItemIds: ['dessert'],
      );
      final oneItem = [
        CartItemModel(
          product: ProductModel(
            id: 'samosa',
            name: 'Samosa',
            description: '',
            price: 20,
          ),
        ),
      ];
      final twoDifferentItems = [
        ...oneItem,
        CartItemModel(
          product: ProductModel(
            id: 'veg-momo',
            name: 'Veg momo',
            description: '',
            price: 50,
          ),
        ),
      ];

      expect(
        OfferService.isFreebieEligible(
          offer: offer,
          cart: oneItem,
          cartSubtotal: 20,
        ),
        isFalse,
      );
      expect(
        OfferService.isFreebieEligible(
          offer: offer,
          cart: twoDifferentItems,
          cartSubtotal: 70,
        ),
        isTrue,
      );
      expect(
        OfferService.isFreebieEligible(
          offer: offer,
          cart: [oneItem.first.copyWith(quantity: 2)],
          cartSubtotal: 40,
        ),
        isTrue,
      );

      const higherThresholdOffer = OfferModel(
        id: 'freebie-3',
        title: 'Free side',
        discountType: DiscountType.flat,
        discountValue: 0,
        qualifyingItemId: 'samosa',
        qualifyingItemQuantity: 3,
        isFreebie: true,
        freeItemIds: ['dessert'],
      );
      expect(
        OfferService.isFreebieEligible(
          offer: higherThresholdOffer,
          cart: twoDifferentItems,
          cartSubtotal: 70,
        ),
        isFalse,
      );
    });

    test('orders eligible freebies newest first and excludes other offers', () {
      final cart = [
        CartItemModel(
          product: ProductModel(
            id: 'meal',
            name: 'Meal',
            description: '',
            price: 100,
          ),
          quantity: 2,
        ),
      ];
      OfferModel freebie(
        String id, {
        required DateTime createdAt,
        double minOrderValue = 0,
      }) =>
          OfferModel(
            id: id,
            title: id,
            discountType: DiscountType.flat,
            discountValue: 0,
            minOrderValue: minOrderValue,
            qualifyingItemId: 'meal',
            qualifyingItemQuantity: 2,
            isFreebie: true,
            createdAt: createdAt,
          );

      final eligible = OfferService.newestEligibleFreebiesForCart(
        offers: [
          freebie('older', createdAt: DateTime(2026, 1, 1)),
          freebie('newer', createdAt: DateTime(2026, 2, 1)),
          freebie(
            'not-eligible',
            createdAt: DateTime(2026, 3, 1),
            minOrderValue: 500,
          ),
          _offer('discount', 100),
        ],
        cart: cart,
        cartSubtotal: 200,
      );

      expect(eligible.map((offer) => offer.id), ['newer', 'older']);
      expect(
        OfferService.additionalEligibilityLabel(eligible.length - 1),
        'and 1 more',
      );
      expect(OfferService.additionalEligibilityLabel(2), 'and 2 more');
      expect(OfferService.additionalEligibilityLabel(3), 'and 3 more');
      expect(OfferService.additionalEligibilityLabel(0), isNull);
    });

    test('parses a stored freebie quantity string instead of defaulting to 1',
        () {
      final offer = OfferModel.fromJson({
        'id': 'freebie',
        'title': 'Buy 2 Get 1',
        'offer_type': 'freebie',
        'discount_type': 'flat',
        'discount_value': 0,
        'qualifying_item_id': 'samosa',
        'qualifying_item_quantity': '2',
        'free_item_ids': ['dessert'],
      });

      expect(offer.qualifyingItemQuantity, 2);
    });

    test(
        'remaining unlock amount is calculated dynamically from subtotal and minimum order',
        () {
      final offer = OfferModel(
        id: 'offer-1',
        title: 'Flat ₹150 OFF',
        description: 'Flat discount',
        discountType: DiscountType.flat,
        discountValue: 150,
        minOrderValue: 500,
        startDate: DateTime(2025, 1, 1),
        endDate: DateTime(2030, 1, 1),
        status: OfferStatus.active,
      );

      expect(offer.remainingForCart(378), 122);
      expect(offer.remainingForCart(450), 50);
      expect(offer.remainingForCart(500), 0);
      expect(offer.remainingForCart(600), 0);
    });

    test(
        'offer discount is capped by the eligible amount and supports percentage offers',
        () {
      final flatOffer = OfferModel(
        id: 'flat-offer',
        title: 'Flat ₹150 OFF',
        description: 'Flat discount',
        discountType: DiscountType.flat,
        discountValue: 150,
        minOrderValue: 500,
        startDate: DateTime(2025, 1, 1),
        endDate: DateTime(2030, 1, 1),
        status: OfferStatus.active,
      );

      final percentOffer = OfferModel(
        id: 'percent-offer',
        title: '20% OFF',
        description: 'Percentage discount',
        discountType: DiscountType.percentage,
        discountValue: 20,
        minOrderValue: 500,
        startDate: DateTime(2025, 1, 1),
        endDate: DateTime(2030, 1, 1),
        status: OfferStatus.active,
      );

      expect(flatOffer.calculateDiscount(500), 150);
      expect(flatOffer.calculateDiscount(300), 0);
      expect(percentOffer.calculateDiscount(800), 160);
      expect(percentOffer.calculateDiscount(50), 0);
    });
  });
}

OfferModel _offer(String id, double minimumOrder) => OfferModel(
      id: id,
      title: 'Flat ₹150 OFF',
      discountType: DiscountType.flat,
      discountValue: 150,
      minOrderValue: minimumOrder,
      startDate: DateTime(2025, 1, 1),
      endDate: DateTime(2030, 1, 1),
    );

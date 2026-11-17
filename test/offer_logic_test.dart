import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/offer_model.dart';

void main() {
  group('offer logic', () {
    test('calculates remaining unlock amount from the eligible subtotal', () {
      final offer = OfferModel(
        id: 'o1',
        title: 'Flat ₹150 OFF',
        description: 'Get ₹150 off',
        discountType: DiscountType.flat,
        discountValue: 150,
        minOrderValue: 500,
        startDate: DateTime(2024, 1, 1),
        endDate: DateTime(2030, 1, 1),
        status: OfferStatus.active,
      );

      expect(offer.remainingForCart(378), 122);
      expect(offer.remainingForCart(450), 50);
      expect(offer.remainingForCart(500), 0);
      expect(offer.remainingForCart(600), 0);
    });

    test('caps flat discounts by the eligible subtotal', () {
      final offer = OfferModel(
        id: 'o2',
        title: 'Flat ₹150 OFF',
        description: 'Get ₹150 off',
        discountType: DiscountType.flat,
        discountValue: 150,
        startDate: DateTime(2024, 1, 1),
        endDate: DateTime(2030, 1, 1),
        status: OfferStatus.active,
      );

      expect(offer.calculateDiscount(100), 100);
      expect(offer.calculateDiscount(600), 150);
    });

    test('parses Firestore fields and keeps home metadata values', () {
      final data = {
        'title': 'Flat ₹150 OFF',
        'description': 'Get 150 off',
        'discountType': 'flat',
        'discountValue': 150,
        'minOrderValue': 500,
        'startDate': DateTime(2024, 1, 1),
        'endDate': DateTime(2030, 1, 1),
        'status': 'active',
        'imageUrl': 'https://example.com/offer.png',
        'showOnHome': true,
        'homePriority': 3,
        'applicableSubCategoryId': 'sub_1',
      };

      final offer = OfferModel.fromFirestore(
        _FakeOfferDocument(id: 'o1', fields: data),
      );
      expect(offer.id, 'o1');
      expect(offer.showOnHome, isTrue);
      expect(offer.homePriority, 3);
      expect(offer.applicableSubCategoryId, 'sub_1');
    });
  });
}

class _FakeOfferDocument {
  final String id;
  final Map<String, dynamic> fields;

  const _FakeOfferDocument({required this.id, required this.fields});

  Map<String, dynamic> data() => fields;
}

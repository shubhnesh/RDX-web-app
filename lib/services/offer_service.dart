import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import '../models/cart_item_model.dart';
import '../models/offer_model.dart';

class OfferService {
  final FirebaseFirestore _db;
  final CacheService _cache;

  OfferService({FirebaseFirestore? firestore, CacheService? cache})
      : _db = firestore ?? FirebaseFirestore.instance,
        _cache = cache ?? CacheService.instance;

  CollectionReference get _col => _db.collection('offers');

  Future<List<OfferModel>> fetchOffers({bool forceRefresh = false}) async {
    if (forceRefresh) await _cache.remove(CacheKeys.offers);

    return _cache.getOrFetch<List<OfferModel>>(
      key: CacheKeys.offers,
      ttl: CacheTtl.promotions,
      fetch: () async {
        try {
          final snap = await _col.orderBy('start_date', descending: true).get();
          return snap.docs.map((doc) => OfferModel.fromFirestore(doc)).toList();
        } on FirebaseException {
          final snap = await _col.get();
          return snap.docs.map((doc) => OfferModel.fromFirestore(doc)).toList();
        }
      },
      encode: _encodeOffers,
      decode: _decodeOffers,
    );
  }

  Future<List<OfferModel>> fetchActiveOffers() async {
    final all = await fetchOffers();
    return filterActiveOffers(all);
  }

  Stream<ActiveOffersSnapshot> watchActiveOffers() async* {
    final cachedPayload = _cache.getPayload(CacheKeys.offers);
    var hasCachedSnapshot = false;
    if (cachedPayload is List) {
      try {
        final cached = _decodeOffers(cachedPayload);
        hasCachedSnapshot = true;
        yield ActiveOffersSnapshot(
          offers: filterActiveOffers(cached),
          isFromCache: true,
        );
      } catch (_) {}
    }

    yield* _col
        .snapshots(includeMetadataChanges: true)
        .where(
          (snapshot) => !hasCachedSnapshot || !snapshot.metadata.isFromCache,
        )
        .asyncMap((snapshot) async {
      final all = snapshot.docs.map(OfferModel.fromFirestore).toList()
        ..sort((a, b) {
          final priority = b.homePriority.compareTo(a.homePriority);
          if (priority != 0) return priority;
          return b.startDate.compareTo(a.startDate);
        });
      final active = filterActiveOffers(all);
      try {
        await _cache.put(CacheKeys.offers, _encodeOffers(all));
      } catch (_) {}
      return ActiveOffersSnapshot(
        offers: active,
        isFromCache: snapshot.metadata.isFromCache,
      );
    });
  }

  List<Map<String, Object?>> _encodeOffers(List<OfferModel> offers) {
    return offers
        .map((offer) => {
              'id': offer.id,
              'title': offer.title,
              'description': offer.description,
              'discount_type': offer.discountType == DiscountType.percentage
                  ? 'percentage'
                  : 'flat',
              'discount_value': offer.discountValue,
              'min_order_value': offer.minOrderValue,
              'max_discount': offer.maxDiscount,
              'start_date': offer.startDate.toIso8601String(),
              'end_date': offer.endDate.toIso8601String(),
              'status': offer.status.name,
              'image_url': offer.imageUrl,
              'usage_limit': offer.usageLimit,
              'usage_count': offer.usageCount,
              'auto_apply': offer.autoApply,
              'show_on_home': offer.showOnHome,
              'home_priority': offer.homePriority,
              'applicable_sub_category_id': offer.applicableSubCategoryId,
              'applicable_item_id': offer.applicableItemId,
            })
        .toList();
  }

  List<OfferModel> _decodeOffers(dynamic payload) {
    final raw = payload as List<dynamic>? ?? const [];
    return raw.whereType<Map>().map((entry) {
      final map = Map<String, dynamic>.from(entry);
      final type = (map['discount_type'] ?? '').toString().toLowerCase();
      final statusName = map['status']?.toString().toLowerCase();
      final status = OfferStatus.values.firstWhere(
        (value) => value.name == statusName,
        orElse: () => OfferStatus.active,
      );
      return OfferModel(
        id: map['id']?.toString() ?? '',
        title: (map['title'] ?? '').toString(),
        description: map['description']?.toString() ?? '',
        discountType: type.contains('percent')
            ? DiscountType.percentage
            : DiscountType.flat,
        discountValue: (map['discount_value'] as num?)?.toDouble() ?? 0,
        minOrderValue: (map['min_order_value'] as num?)?.toDouble(),
        maxDiscount: (map['max_discount'] as num?)?.toDouble(),
        startDate: DateTime.tryParse(map['start_date']?.toString() ?? '') ??
            DateTime.now(),
        endDate: DateTime.tryParse(map['end_date']?.toString() ?? '') ??
            DateTime.now(),
        status: status,
        imageUrl: map['image_url']?.toString(),
        usageLimit: (map['usage_limit'] as num?)?.toInt() ?? 0,
        usageCount: (map['usage_count'] as num?)?.toInt() ?? 0,
        autoApply: map['auto_apply'] == true,
        showOnHome: map['show_on_home'] == true,
        homePriority: (map['home_priority'] as num?)?.toInt() ?? 0,
        applicableSubCategoryId: map['applicable_sub_category_id']?.toString(),
        applicableItemId: map['applicable_item_id']?.toString(),
      );
    }).toList();
  }

  static List<OfferModel> filterActiveOffers(
    Iterable<OfferModel> offers, {
    DateTime? now,
  }) {
    final currentTime = now ?? DateTime.now();
    return offers.where((offer) {
      return offer.status == OfferStatus.active &&
          !currentTime.isBefore(offer.startDate) &&
          !currentTime.isAfter(offer.endDate);
    }).toList();
  }

  static List<OfferModel> filterFeaturedOffers(
    Iterable<OfferModel> offers, {
    DateTime? now,
  }) {
    final active = filterActiveOffers(offers, now: now)
      ..sort((a, b) => b.homePriority.compareTo(a.homePriority));
    return active.where((offer) => offer.showOnHome).toList();
  }

  static double determineEligibleSubtotal({
    required OfferModel offer,
    required List<CartItemModel> cart,
  }) {
    if (cart.isEmpty) return 0;

    final itemScope = offer.applicableItemId?.trim();
    final categoryScope = offer.applicableSubCategoryId?.trim();

    if (itemScope != null && itemScope.isNotEmpty) {
      return cart
          .where((item) => item.product.id == itemScope)
          .fold(0.0, (total, item) => total + item.total);
    }

    if (categoryScope != null && categoryScope.isNotEmpty) {
      return cart
          .where((item) =>
              item.product.subCategoryId == categoryScope ||
              item.product.subCategory.trim().toLowerCase() ==
                  categoryScope.toLowerCase())
          .fold(0.0, (total, item) => total + item.total);
    }

    return cart.fold(0.0, (total, item) => total + item.total);
  }

  static OfferModel? nextOfferForCart(
    Iterable<OfferModel> offers,
    List<CartItemModel> cart, {
    DateTime? now,
  }) {
    OfferModel? nextOffer;
    var smallestRemaining = double.infinity;

    for (final offer in filterActiveOffers(offers, now: now)) {
      final threshold = offer.minOrderValue;
      if (threshold == null || threshold <= 0) continue;

      final eligibleSubtotal = determineEligibleSubtotal(
        offer: offer,
        cart: cart,
      );
      final remaining = threshold - eligibleSubtotal;

      if (remaining > 0) {
        if (remaining < smallestRemaining) {
          nextOffer = offer;
          smallestRemaining = remaining;
        }
      }
    }

    return nextOffer;
  }

  double calculateDiscount({
    required OfferModel offer,
    required double eligibleSubtotal,
  }) {
    return offer.calculateDiscount(eligibleSubtotal);
  }
}

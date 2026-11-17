import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart'; // ← this line is required
import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import '../models/order_model.dart';

class OrderService {
  OrderService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    CacheService? cache,
    FirebaseFunctions? functions,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _cache = cache ?? CacheService.instance,
        _functions =
            functions ?? FirebaseFunctions.instanceFor(region: 'us-central1');

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final CacheService _cache;
  final FirebaseFunctions _functions;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('orders');

  String? get _uid => _auth.currentUser?.uid;

  static double calculatePayableTotal({
    required double itemTotal,
    required double couponDiscount,
    required double deliveryFee,
    required double taxes,
  }) {
    final appliedDiscount =
        couponDiscount.clamp(0.0, itemTotal > 0 ? itemTotal : 0.0).toDouble();
    return itemTotal - appliedDiscount + deliveryFee + taxes;
  }

  /// Places an order using the trusted Cloud Function.
  /// The client must NEVER send prices, totals, taxes, or discounts.
  Future<OrderModel> placeOrder({
    required List<Map<String, dynamic>> items,
    String? couponCode,
    String? offerId,
    required String deliveryAddress,
    required String deliverySubAddress,
    required String paymentMethod,
    String? customerName,
    String? customerPhone,
    int rewardPointsToUse = 0,
    required String idempotencyKey,
  }) async {
    final user = _auth.currentUser;
    final uid = user?.uid;

    if (uid == null) {
      throw Exception('You must be signed in to place an order.');
    }

    if (items.isEmpty) {
      throw Exception('Your cart is empty.');
    }

    // Clean the items — only send safe fields
    final orderItems = items.map((item) {
      final productId = item['product_id']?.toString().trim() ?? '';
      if (productId.isEmpty) {
        throw ArgumentError('Every order item must include a product ID.');
      }

      return {
        'product_id': productId,
        'quantity': item['quantity'],
        'size': item['size']?.toString() ?? item['selected_size']?.toString(),
        'notes': item['notes']?.toString(),
        if (item['extra_for_product_id'] != null)
          'extra_for_product_id':
              item['extra_for_product_id'].toString().trim(),
      };
    }).toList();

    try {
      final result = await _functions.httpsCallable('createUserOrder').call({
        'items': orderItems,
        'coupon_code': couponCode?.trim(),
        'offer_id': offerId?.trim(),
        'delivery_address': deliveryAddress.trim(),
        'delivery_sub_address': deliverySubAddress.trim(),
        'payment_method': paymentMethod,
        'customer_name':
            (customerName ?? user?.displayName ?? 'Customer').trim(),
        'customer_phone': (customerPhone ?? user?.phoneNumber ?? '').trim(),
        'reward_points_to_use': rewardPointsToUse,
        'idempotency_key': idempotencyKey,
      });

      final data = result.data;

      if (data is! Map) {
        throw StateError('Order service returned an invalid response.');
      }

      // The Cloud Function returns the full order with server-calculated values
      return OrderModel.fromJson(Map<String, dynamic>.from(data));
    } on FirebaseFunctionsException catch (e) {
      // Surface clear messages from the Cloud Function
      throw Exception(e.message ?? 'Failed to place order. Please try again.');
    } catch (e) {
      throw Exception('Failed to place order. Please try again.');
    }
  }

  Future<OrderModel> cancelOrder(OrderModel order, {String? reason}) async {
    final uid = _uid;
    if (uid == null || order.customerId != uid) {
      throw Exception('You can only cancel your own orders.');
    }

    try {
      final result = await _functions.httpsCallable('cancelUserOrder').call({
        'order_id': order.id,
        'reason': reason,
      });
      if (result.data is! Map) {
        throw StateError('Order service returned an invalid response.');
      }
      final response = Map<String, dynamic>.from(result.data as Map);
      if (response['status'] != OrderStatus.cancelled.name) {
        throw StateError('Order cancellation was not confirmed.');
      }
      return order.copyWith(
        status: OrderStatus.cancelled,
        rewardPointsEarned: _readInt(response['reward_points_earned']),
        rewardPointsRefunded: _readInt(response['reward_points_refunded']),
        rewardPointsReversed: _readInt(response['reward_points_reversed']),
      );
    } on FirebaseFunctionsException catch (error) {
      throw Exception(
        error.message ?? 'Could not cancel this order. Please try again.',
      );
    }
  }

  Future<OrderModel?> fetchOrderById(String id) async {
    final uid = _uid;
    if (uid == null) return null;

    final doc = await _col.doc(id).get();
    if (!doc.exists) return null;

    final order = OrderModel.fromFirestore(doc);
    return order.customerId == uid ? order : null;
  }

  Future<List<OrderModel>> fetchUserOrders({bool forceRefresh = false}) async {
    final uid = _uid;
    if (uid == null) return [];

    final key = CacheKeys.userOrders(uid);
    if (forceRefresh) await _cache.remove(key);

    return _cache.getOrFetch<List<OrderModel>>(
      key: key,
      ttl: CacheTtl.orders,
      fetch: () async {
        try {
          final snapshot = await _col
              .where('customer_id', isEqualTo: uid)
              .orderBy('created_at', descending: true)
              .get();
          return snapshot.docs
              .map(OrderModel.fromFirestore)
              .where((order) => order.customerId == uid)
              .toList();
        } on FirebaseException catch (e) {
          if (e.code == 'failed-precondition') {
            final snapshot =
                await _col.where('customer_id', isEqualTo: uid).get();
            final list = snapshot.docs
                .map(OrderModel.fromFirestore)
                .where((order) => order.customerId == uid)
                .toList();
            list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
            return list;
          }
          rethrow;
        }
      },
      encode: (list) => list.map((o) {
        final json = o.toJson();
        json['id'] = o.id;
        // Convert Timestamp/FieldValue-unfriendly values for Hive JSON
        json['created_at'] = o.createdAt.toIso8601String();
        json.remove('updated_at');
        return json;
      }).toList(),
      decode: (payload) {
        final raw = payload as List<dynamic>? ?? const [];
        return raw
            .whereType<Map>()
            .map((m) => OrderModel.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      },
    );
  }

  Stream<List<OrderModel>> watchUserOrders() {
    final uid = _uid;
    if (uid == null) return Stream.value([]);
    final key = CacheKeys.userOrders(uid);
    final hasCachedSnapshot = _cache.getPayload(key) != null;
    return _cache.watch<List<OrderModel>>(
      key: key,
      source: _col
          .where('customer_id', isEqualTo: uid)
          .snapshots(includeMetadataChanges: true)
          .where((snapshot) =>
              !hasCachedSnapshot || !snapshot.metadata.isFromCache)
          .map((snap) {
        final list = snap.docs
            .map(OrderModel.fromFirestore)
            .where((order) => order.customerId == uid)
            .toList();
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      }),
      encode: (list) => list.map((order) {
        final json = order.toJson();
        json['id'] = order.id;
        json['created_at'] = order.createdAt.toIso8601String();
        json.remove('updated_at');
        return json;
      }).toList(),
      decode: (payload) {
        final raw = payload as List<dynamic>? ?? const [];
        return raw
            .whereType<Map>()
            .map((m) => OrderModel.fromJson(Map<String, dynamic>.from(m)))
            .toList();
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Helpers — avoid hard casts that throw when cart maps use String numbers
  // ---------------------------------------------------------------------------
  int _readInt(Object? value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}

import 'dart:async';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../models/order_model.dart';

final razorpayPaymentServiceProvider = Provider<RazorpayPaymentService>(
  (ref) {
    final auth = FirebaseAuth.instance;
    return RazorpayPaymentService(
      functions: FirebaseFunctions.instanceFor(
        app: auth.app,
        region: 'us-central1',
      ),
      auth: auth,
    );
  },
);

class RazorpayPaymentCancelledException implements Exception {
  const RazorpayPaymentCancelledException();

  @override
  String toString() => 'Payment was cancelled.';
}

class RazorpayPaymentService {
  RazorpayPaymentService({
    required FirebaseFunctions functions,
    required FirebaseAuth auth,
  })  : _functions = functions,
        _auth = auth;

  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;
  bool _checkoutInProgress = false;

  Future<OrderModel> payForOrder({
    required String orderId,
    String? customerName,
    String? customerPhone,
  }) async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      throw UnsupportedError(
        'Razorpay checkout is available on Android and iOS. '
        'Choose Cash on Delivery instead.',
      );
    }
    if (_checkoutInProgress) {
      throw StateError('A Razorpay checkout is already in progress.');
    }

    _checkoutInProgress = true;
    Razorpay? checkout;
    try {
      final orderData = _asMap(
        await _callAuthenticated('createRazorpayOrder', {'order_id': orderId}),
        'createRazorpayOrder',
      );

      if (orderData['is_paid'] == true) {
        return _requirePaidOnlineOrder(
          orderData['order'],
          orderId,
          'createRazorpayOrder order',
        );
      }

      final keyId = orderData['key_id'];
      final razorpayOrderId = orderData['razorpay_order_id'];
      final amount = orderData['amount'];
      if (keyId is! String ||
          keyId.isEmpty ||
          razorpayOrderId is! String ||
          razorpayOrderId.isEmpty ||
          amount is! num ||
          amount <= 0 ||
          orderData['currency'] != 'INR') {
        throw StateError('Razorpay returned invalid checkout details.');
      }

      final completer = Completer<PaymentSuccessResponse>();
      checkout = Razorpay();
      checkout.on(
        Razorpay.EVENT_PAYMENT_SUCCESS,
        (PaymentSuccessResponse response) {
          if (!completer.isCompleted) completer.complete(response);
        },
      );
      checkout.on(
        Razorpay.EVENT_PAYMENT_ERROR,
        (PaymentFailureResponse response) {
          if (completer.isCompleted) return;
          if (response.code == Razorpay.PAYMENT_CANCELLED) {
            completer.completeError(
              const RazorpayPaymentCancelledException(),
            );
            return;
          }
          final message = response.message?.trim();
          completer.completeError(
            StateError(
              message == null || message.isEmpty
                  ? 'Razorpay could not complete the payment.'
                  : message,
            ),
          );
        },
      );

      checkout.open({
        'key': keyId,
        'amount': amount,
        'currency': 'INR',
        'name': 'RDX',
        'description': 'Order $orderId',
        'order_id': razorpayOrderId,
        'prefill': {
          if (customerName != null && customerName.trim().isNotEmpty)
            'name': customerName.trim(),
          if (customerPhone != null && customerPhone.trim().isNotEmpty)
            'contact': customerPhone.trim(),
        },
      });

      final payment = await completer.future;
      final paymentId = payment.paymentId;
      final signature = payment.signature;
      if (paymentId == null ||
          paymentId.isEmpty ||
          signature == null ||
          signature.isEmpty) {
        throw StateError('Razorpay returned incomplete payment details.');
      }

      final verification = await _callAuthenticated(
        'verifyRazorpayPayment',
        {
          'order_id': orderId,
          'razorpay_order_id': payment.orderId ?? razorpayOrderId,
          'razorpay_payment_id': paymentId,
          'razorpay_signature': signature,
        },
      );
      return _requirePaidOnlineOrder(
        verification,
        orderId,
        'verifyRazorpayPayment',
      );
    } finally {
      checkout?.clear();
      _checkoutInProgress = false;
    }
  }

  Future<Object?> _callAuthenticated(
    String callableName,
    Map<String, dynamic> data,
  ) async {
    final user = await _refreshAuthToken();
    final callable = _functions.httpsCallable(callableName);
    try {
      return (await callable.call(data)).data;
    } on FirebaseFunctionsException catch (error) {
      if (error.code != 'unauthenticated') rethrow;

      await _refreshAuthToken(expectedUid: user.uid);
      return (await callable.call(data)).data;
    }
  }

  Future<User> _refreshAuthToken({String? expectedUid}) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError(
        'Your sign-in session has expired. Sign in again to complete payment.',
      );
    }
    if (expectedUid != null && user.uid != expectedUid) {
      throw StateError(
        'Your sign-in session changed. Sign in again to complete payment.',
      );
    }

    final token = await user.getIdToken(true);
    if (token == null || token.isEmpty) {
      throw StateError(
        'Firebase could not refresh your sign-in session. '
        'Sign in again to complete payment.',
      );
    }
    if (_auth.currentUser?.uid != user.uid) {
      throw StateError(
        'Your sign-in session changed. Sign in again to complete payment.',
      );
    }
    return user;
  }

  Map<String, dynamic> _asMap(Object? value, String operation) {
    if (value is! Map) {
      throw StateError('$operation returned an invalid response.');
    }
    return Map<String, dynamic>.from(value);
  }

  OrderModel _requirePaidOnlineOrder(
    Object? value,
    String orderId,
    String operation,
  ) {
    final order = OrderModel.fromJson(_asMap(value, operation));
    if (order.id != orderId ||
        !order.isPaid ||
        order.paymentMethod != PaymentMethod.online) {
      throw StateError(
        'Razorpay could not confirm payment for this order. '
        'Check the order status before trying again.',
      );
    }
    return order;
  }
}

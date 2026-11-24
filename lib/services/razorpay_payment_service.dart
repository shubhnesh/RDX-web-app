import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../models/order_model.dart';

final razorpayPaymentServiceProvider = Provider<RazorpayPaymentService>(
  (ref) => RazorpayPaymentService(
    functions: FirebaseFunctions.instanceFor(region: 'us-central1'),
  ),
);

class RazorpayPaymentCancelledException implements Exception {
  const RazorpayPaymentCancelledException();

  @override
  String toString() => 'Payment was cancelled.';
}

class RazorpayPaymentService {
  RazorpayPaymentService({required FirebaseFunctions functions})
      : _functions = functions;

  final FirebaseFunctions _functions;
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
      final orderResult = await _functions
          .httpsCallable('createRazorpayOrder')
          .call({'order_id': orderId});
      final orderData = _asMap(orderResult.data, 'createRazorpayOrder');

      if (orderData['is_paid'] == true) {
        return OrderModel.fromJson(
          _asMap(orderData['order'], 'createRazorpayOrder order'),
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

      final verification =
          await _functions.httpsCallable('verifyRazorpayPayment').call({
        'order_id': orderId,
        'razorpay_order_id': payment.orderId ?? razorpayOrderId,
        'razorpay_payment_id': paymentId,
        'razorpay_signature': signature,
      });
      return OrderModel.fromJson(
        _asMap(verification.data, 'verifyRazorpayPayment'),
      );
    } finally {
      checkout?.clear();
      _checkoutInProgress = false;
    }
  }

  Map<String, dynamic> _asMap(Object? value, String operation) {
    if (value is! Map) {
      throw StateError('$operation returned an invalid response.');
    }
    return Map<String, dynamic>.from(value);
  }
}

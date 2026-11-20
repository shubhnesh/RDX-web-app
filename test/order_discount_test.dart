// import 'package:flutter_test/flutter_test.dart';
// import 'package:rdx_app/models/order_model.dart';
// import 'package:rdx_app/services/order_service.dart';

// void main() {
//   group('order coupon discount', () {
//     test('payable total subtracts the coupon before fees and taxes', () {
//       final total = OrderService.calculatePayableTotal(
//         itemTotal: 500,
//         couponDiscount: 100,
//         deliveryFee: 45,
//         taxes: 76,
//       );

//       expect(total, 521);
//     });

//     test('coupon discount cannot reduce the item total below zero', () {
//       final total = OrderService.calculatePayableTotal(
//         itemTotal: 500,
//         couponDiscount: 600,
//         deliveryFee: 45,
//         taxes: 76,
//       );

//       expect(total, 121);
//     });

//     test('order JSON stores coupon details and round-trips them', () {
//       final order = OrderModel(
//         id: 'order-1',
//         customerName: 'Customer',
//         customerPhone: '',
//         deliveryAddress: 'Address',
//         status: OrderStatus.pending,
//         total: 521,
//         itemTotal: 500,
//         couponDiscount: 100,
//         couponCode: 'SAVE100',
//         deliveryFee: 45,
//         taxes: 76,
//         createdAt: DateTime(2026, 9, 29),
//         items: const [],
//       );

//       final json = order.toJson();
//       expect(json['total'], 521);
//       expect(json['item_total'], 500);
//       expect(json['coupon_discount'], 100);
//       expect(json['coupon_code'], 'SAVE100');

//       final restored = OrderModel.fromJson(json);
//       expect(restored.total, 521);
//       expect(restored.couponDiscount, 100);
//       expect(restored.couponCode, 'SAVE100');
//     });
//   });
// }

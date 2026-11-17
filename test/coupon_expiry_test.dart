import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/coupon_model.dart';
import 'package:rdx_app/services/coupon_service.dart';

void main() {
  test('active coupon filtering removes expired and not-yet-started coupons',
      () {
    final now = DateTime(2026, 9, 29, 12);
    final coupons = [
      _coupon('active', now.subtract(const Duration(days: 1)),
          now.add(const Duration(days: 1))),
      _coupon('expired', now.subtract(const Duration(days: 2)),
          now.subtract(const Duration(seconds: 1))),
      _coupon('upcoming', now.add(const Duration(seconds: 1)),
          now.add(const Duration(days: 2))),
    ];

    final active = CouponService.filterActiveCoupons(coupons, now: now);

    expect(active.map((coupon) => coupon.id), ['active']);
  });
}

CouponModel _coupon(String id, DateTime startDate, DateTime endDate) {
  return CouponModel(
    id: id,
    code: id.toUpperCase(),
    title: id,
    discountType: DiscountType.flat,
    discountValue: 10,
    startDate: startDate,
    endDate: endDate,
  );
}

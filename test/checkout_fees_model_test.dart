import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/checkout_fees_model.dart';

void main() {
  group('checkout GST estimate', () {
    test('calculates GST even when other fees are disabled', () {
      const fees = CheckoutFees(
        enabled: false,
        gstPercent: 5,
      );

      expect(fees.gstOn(200), 10);
      expect(fees.gstLabel(), 'GST (5%)');
    });

    test('returns zero for a zero or non-taxable base', () {
      const fees = CheckoutFees(gstPercent: 5);

      expect(fees.gstOn(0), 0);
      expect(fees.gstOn(-10), 0);
    });
  });
}

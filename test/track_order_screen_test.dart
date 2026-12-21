import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/providers/auth_provider.dart';
import 'package:rdx_app/providers/order_provider.dart';
import 'package:rdx_app/screens/order/track_order_screen.dart';
import 'package:rdx_app/services/order_service.dart';

void main() {
  testWidgets(
    'Return to Home is only shown when tracking from order success',
    (tester) async {
      Future<void> pumpTrackOrder({required bool showReturnToHome}) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateProvider.overrideWith(
                (ref) => const Stream<User?>.empty(),
              ),
              orderServiceProvider.overrideWithValue(_TestOrderService()),
              orderControllerProvider.overrideWith(
                (ref) => OrderController(ref.read(orderServiceProvider)),
              ),
            ],
            child: MaterialApp(
              home: TrackOrderScreen(
                showReturnToHome: showReturnToHome,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pumpTrackOrder(showReturnToHome: true);
      expect(find.text('Return to Home'), findsOneWidget);

      await pumpTrackOrder(showReturnToHome: false);
      expect(find.text('Return to Home'), findsNothing);
    },
  );
}

class _TestOrderService implements OrderService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

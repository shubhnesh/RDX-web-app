import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rdx_app/models/address_model.dart';
import 'package:rdx_app/providers/address_provider.dart';
import 'package:rdx_app/screens/settings/saved_addresses_screen.dart';
import 'package:rdx_app/services/address_service.dart';

void main() {
  testWidgets(
    'Done stays disabled for the default address until a different address is selected',
    (tester) async {
      final addresses = [
        const AddressModel(
          id: 'home',
          label: 'Home',
          tag: '',
          addressLine: 'Home address',
          imageUrl: '',
          isDefault: true,
        ),
        const AddressModel(
          id: 'work',
          label: 'Work',
          tag: '',
          addressLine: 'Work address',
          imageUrl: '',
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            addressControllerProvider.overrideWith(
              (ref) => AddressController(_TestAddressService(addresses)),
            ),
          ],
          child: const MaterialApp(
            home: SavedAddressesScreen(selectionMode: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      ElevatedButton doneButton() => tester.widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Done'),
          );

      expect(doneButton().onPressed, isNull);

      await tester.tap(find.text('Home'));
      await tester.pump();
      expect(doneButton().onPressed, isNull);

      await tester.tap(find.text('Work'));
      await tester.pump();
      expect(doneButton().onPressed, isNotNull);
    },
  );
}

class _TestAddressService implements AddressService {
  _TestAddressService(this.addresses);

  final List<AddressModel> addresses;

  @override
  List<AddressModel>? readCachedAddresses() => addresses;

  @override
  Future<List<AddressModel>> fetchAddresses({
    bool forceRefresh = false,
  }) async =>
      addresses;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

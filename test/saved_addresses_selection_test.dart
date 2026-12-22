import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rdx_app/core/router/app_router.dart';
import 'package:rdx_app/models/address_model.dart';
import 'package:rdx_app/providers/address_provider.dart';
import 'package:rdx_app/screens/settings/address_editor_screen.dart';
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

  testWidgets(
    'manual delivery address can be used when all saved-address slots are full',
    (tester) async {
      final addresses = [
        _address('home'),
        _address('work'),
        _address('other'),
      ];
      final container = ProviderContainer(
        overrides: [
          addressControllerProvider.overrideWith(
            (ref) => AddressController(_TestAddressService(addresses)),
          ),
        ],
      );
      final router = GoRouter(
        initialLocation: '/home/saved-addresses',
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) => const Scaffold(),
            routes: [
              GoRoute(
                path: 'saved-addresses',
                builder: (context, state) =>
                    const SavedAddressesScreen(selectionMode: true),
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.addressEditor,
            builder: (context, state) => AddressEditorScreen(
              manualEntry: state.extra == 'manual',
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Enter address manually'), findsOneWidget);
      await tester.tap(find.text('Enter address manually'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        '42 Example Street, Springfield',
      );
      await tester.pump();
      await tester.tap(find.text('Use This Address'));
      await tester.pumpAndSettle();

      expect(find.text('Done'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      final selected = container.read(selectedAddressProvider);
      expect(selected?.id, isEmpty);
      expect(selected?.addressLine, '42 Example Street, Springfield');
      expect(container.read(addressControllerProvider).valueOrNull, addresses);

      router.dispose();
      container.dispose();
    },
  );
}

AddressModel _address(String id) => AddressModel(
      id: id,
      label: id,
      tag: '',
      addressLine: '$id address',
      imageUrl: '',
    );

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

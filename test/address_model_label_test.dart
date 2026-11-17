import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/address_model.dart';

void main() {
  group('AddressModel labels', () {
    test('preserves the selected Home and Work label types', () {
      final home = AddressModel.fromMap(
        {
          'label': 'Home',
          'label_type': 'home',
          'tag': '',
          'address_line': '1 Main Street',
          'image': '',
        },
        'home-id',
      );
      final work = AddressModel.fromMap(
        {
          'label': 'Work',
          'label_type': 'work',
          'tag': '',
          'address_line': '2 Main Street',
          'image': '',
        },
        'work-id',
      );

      expect(home.labelType, 'home');
      expect(work.labelType, 'work');
    });

    test('preserves custom Other labels and infers legacy labels', () {
      final custom = AddressModel.fromMap(
        {
          'label': "Parent's house",
          'label_type': 'other',
          'tag': '',
          'address_line': '3 Main Street',
          'image': '',
        },
        'custom-id',
      );
      final legacyOffice = AddressModel.fromMap(
        {
          'label': 'Office',
          'tag': '',
          'address_line': '4 Main Street',
          'image': '',
        },
        'legacy-id',
      );

      expect(custom.labelType, 'other');
      expect(custom.copyWith(id: 'saved-id').id, 'saved-id');
      expect(legacyOffice.labelType, 'work');
    });
  });
}

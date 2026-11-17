import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/user_profile_model.dart';

void main() {
  group('UserProfileModel theme mode', () {
    test('reads and preserves a saved theme mode', () {
      final profile = UserProfileModel.fromMap(
        {
          'full_name': 'Alex Example',
          'email': 'alex@example.com',
          'phone': '+15555550123',
          'theme_mode': 'light',
        },
        'user-1',
      );

      expect(profile.themeMode, 'light');
      expect(profile.copyWith(fullName: 'Alex').toMap()['theme_mode'], 'light');
    });

    test('defaults theme mode to unselected for existing profiles', () {
      final profile = UserProfileModel.fromMap(
        {
          'full_name': 'Alex Example',
          'email': 'alex@example.com',
          'phone': '+15555550123',
        },
        'user-1',
      );

      expect(profile.themeMode, isEmpty);
    });
  });
}

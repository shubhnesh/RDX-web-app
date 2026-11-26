import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'core/theme/app_colors.dart';
import 'core/router/app_router.dart';
import 'core/constants/storage_keys.dart';
import 'core/cache/cache_service.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase reads its config directly from the native platform files:
  //   Android -> android/app/google-services.json
  //   iOS     -> ios/Runner/GoogleService-Info.plist
  //   Web     -> the <script> config block in web/index.html
  await Firebase.initializeApp();
  SystemChrome.setPreferredOrientations(
      [DeviceOrientation.portraitUp]);
  await NotificationService.instance.initialize();
  if (!kIsWeb) {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        await FirebaseAppCheck.instance.activate(
          androidProvider: kDebugMode
              ? AndroidProvider.debug
              : AndroidProvider.playIntegrity,
        );
        debugPrint(
          '[AppCheck] Activated Android '
          '${kDebugMode ? 'debug' : 'Play Integrity'} provider.',
        );
        break;
      case TargetPlatform.iOS:
        await FirebaseAppCheck.instance.activate(
          appleProvider: kDebugMode
              ? AppleProvider.debug
              : AppleProvider.appAttestWithDeviceCheckFallback,
        );
        debugPrint(
          '[AppCheck] Activated Apple '
          '${kDebugMode ? 'debug' : 'App Attest'} provider.',
        );
        break;
      default:
        break;
    }
  }
  await Hive.initFlutter();
  await Hive.openBox<bool>(StorageKeys.preferencesBox);
  await Hive.openBox<String>(StorageKeys.themePreferencesBox);
  await CacheService.instance.init();

  runApp(const ProviderScope(child: RdxApp()));
}

class RdxApp extends StatelessWidget {
  const RdxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'RDX',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.background,
        primaryColor: AppColors.primaryRed,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.primaryRed,
          surface: AppColors.surface,
        ),
        fontFamily: 'Poppins',
      ),
      routerConfig: appRouter,
    );
  }
}

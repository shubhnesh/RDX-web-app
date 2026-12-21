import 'dart:async';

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
import 'core/errors/error_handler.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  debugPrint('[Startup] main() started');
  runZonedGuarded<void>(
    () async {
      try {
        WidgetsFlutterBinding.ensureInitialized();
        ErrorHandler.install();
        debugPrint('[Startup] Flutter binding and error handler initialized');
        await _initializeApp();
      } catch (error, stackTrace) {
        ErrorHandler.handle(
          error,
          stackTrace: stackTrace,
          context: 'App startup',
          operation: 'initialize app',
        );
        if (Firebase.apps.isEmpty) {
          _runStartupFailureApp();
        } else {
          _runMainApp();
        }
      }
    },
    (error, stackTrace) {
      debugPrint('[Startup] Uncaught zone error: $error');
      debugPrintStack(stackTrace: stackTrace);
      ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'App startup',
        operation: 'zone guarded startup',
      );
    },
  );
}

Future<void> _initializeApp() async {
  var startupOperation = 'initialize Firebase';

  try {
    debugPrint('[Startup] Firebase initialization started');
    // Firebase reads its config directly from the native platform files:
    //   Android -> android/app/google-services.json
    //   iOS     -> ios/Runner/GoogleService-Info.plist
    //   Web     -> the <script> config block in web/index.html
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp().timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          throw TimeoutException('Firebase initialization timed out');
        },
      );
      debugPrint('[Startup] Firebase initialized');
    } else {
      debugPrint('[Startup] Firebase was already initialized');
    }

    // Non-fatal – orientation failures must not block the app
    startupOperation = 'set preferred orientation';
    try {
      debugPrint('[Startup] Setting portrait orientation');
      await SystemChrome.setPreferredOrientations(
        [DeviceOrientation.portraitUp],
      );
      debugPrint('[Startup] Portrait orientation set');
    } catch (error, stackTrace) {
      debugPrint('[Startup] Portrait orientation failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'App startup',
        operation: startupOperation,
      );
    }

    // Non-fatal – App Check activation failure must not prevent offline / cached UI
    startupOperation = 'activate Firebase App Check';
    debugPrint('[Startup] Firebase App Check activation started');
    await _activateAppCheck();
    debugPrint('[Startup] Firebase App Check activation completed');

    startupOperation = 'initialize local storage';
    debugPrint('[Startup] Hive initialization started');
    await Hive.initFlutter();
    debugPrint('[Startup] Hive.initFlutter completed');
    await Hive.openBox<bool>(StorageKeys.preferencesBox);
    debugPrint('[Startup] Preferences box opened');
    await Hive.openBox<String>(StorageKeys.themePreferencesBox);
    debugPrint('[Startup] Theme preferences box opened');

    // Non-fatal – notification init can fail (permissions, missing config, etc.)
    startupOperation = 'initialize notifications';
    try {
      debugPrint('[Startup] Notification initialization started');
      await NotificationService.instance.initialize().timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          throw TimeoutException('Notification initialization timed out');
        },
      );
      debugPrint('[Startup] Notification initialization completed');
    } catch (error, stackTrace) {
      debugPrint('[Startup] Notification initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      ErrorHandler.handle(
        error,
        stackTrace: stackTrace,
        context: 'App startup',
        operation: startupOperation,
      );
    }

    startupOperation = 'initialize local cache';
    debugPrint('[Startup] Local cache initialization started');
    await CacheService.instance.init();
    debugPrint('[Startup] Local cache initialization completed');

    debugPrint('[Startup] Running main app');
    _runMainApp();
  } catch (error, stackTrace) {
    debugPrint('[Startup] FATAL startup error in "$startupOperation": $error');
    debugPrintStack(stackTrace: stackTrace);
    ErrorHandler.handle(
      error,
      stackTrace: stackTrace,
      context: 'App startup',
      operation: startupOperation,
    );
    if (Firebase.apps.isEmpty) {
      _runStartupFailureApp();
    } else {
      _runMainApp();
    }
  }
}

bool _mainAppStarted = false;

void _runMainApp() {
  if (_mainAppStarted) return;
  _mainAppStarted = true;
  runApp(
    const ProviderScope(
      observers: [AppErrorProviderObserver()],
      child: RdxApp(),
    ),
  );
}

void _runStartupFailureApp() {
  if (_mainAppStarted) return;
  _mainAppStarted = true;
  runApp(
    _StartupFailureApp(
      onRetry: () {
        _mainAppStarted = false;
        return _initializeApp();
      },
    ),
  );
}

class _StartupFailureApp extends StatefulWidget {
  const _StartupFailureApp({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  State<_StartupFailureApp> createState() => _StartupFailureAppState();
}

class _StartupFailureAppState extends State<_StartupFailureApp> {
  bool _isRetrying = false;

  Future<void> _retry() async {
    if (_isRetrying) return;
    setState(() => _isRetrying = true);
    await widget.onRetry();
    if (mounted && !_mainAppStarted) {
      setState(() => _isRetrying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.background,
      ),
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: AppColors.primaryRedDark,
                    size: 44,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Unable to start the app',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'The app could not initialize its services. Please try '
                    'again in a moment.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _isRetrying ? null : _retry,
                    child: Text(_isRetrying ? 'Retrying...' : 'Try again'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _activateAppCheck() async {
  if (kIsWeb) return;

  try {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        debugPrint('[AppCheck] Android activation provider requested');
        await FirebaseAppCheck.instance
            .activate(
          androidProvider: kDebugMode
              ? AndroidProvider.debug
              : AndroidProvider.playIntegrity,
        )
            .timeout(
          const Duration(seconds: 8),
          onTimeout: () {
            throw TimeoutException('Firebase App Check activation timed out');
          },
        );
        debugPrint(
          '[AppCheck] Activated Android '
          '${kDebugMode ? 'debug' : 'Play Integrity'} provider.',
        );
        break;
      case TargetPlatform.iOS:
        debugPrint('[AppCheck] iOS activation provider requested');
        await FirebaseAppCheck.instance
            .activate(
          appleProvider: kDebugMode
              ? AppleProvider.debug
              : AppleProvider.appAttestWithDeviceCheckFallback,
        )
            .timeout(
          const Duration(seconds: 8),
          onTimeout: () {
            throw TimeoutException('Firebase App Check activation timed out');
          },
        );
        debugPrint(
          '[AppCheck] Activated Apple '
          '${kDebugMode ? 'debug' : 'App Attest'} provider.',
        );
        break;
      default:
        break;
    }
  } catch (error, stackTrace) {
    // App Check remains enforced by Firebase; an activation failure must not
    // prevent the app from opening its cached/offline UI.
    ErrorHandler.handle(
      error,
      stackTrace: stackTrace,
      context: 'App startup',
      operation: 'activate Firebase App Check',
    );
  }
}

class RdxApp extends StatefulWidget {
  const RdxApp({super.key});

  @override
  State<RdxApp> createState() => _RdxAppState();
}

class _RdxAppState extends State<RdxApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      debugPrint('[Startup] First app frame rendered');
      NotificationService.instance.markLaunchRouterReady();
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'RDX',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.background,
        primaryColor: AppColors.primaryRedDark,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.primaryRedDark,
          surface: AppColors.surface,
        ),
        fontFamily: 'Poppins',
      ),
      routerConfig: appRouter,
    );
  }
}

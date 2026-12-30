import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'firebase_options.dart';
import 'core/theme/app_colors.dart';
import 'core/router/app_router.dart';
import 'core/constants/storage_keys.dart';
import 'core/cache/cache_service.dart';
import 'core/errors/error_handler.dart';
import 'services/notification_service.dart';

bool _mainAppStarted = false;

Future<void> main() async {
  debugPrint('[Startup] main() started');

  runZonedGuarded<void>(
    () async {
      try {
        WidgetsFlutterBinding.ensureInitialized();

        ErrorHandler.install();

        debugPrint(
          '[Startup] Flutter binding and error handler initialized',
        );

        await _initializeApp();
      } catch (error, stackTrace) {
        _logStartupError(
          error,
          stackTrace,
          operation: 'initialize app',
        );

        _runStartupFailureApp();
      }
    },
    (error, stackTrace) {
      _logStartupError(
        error,
        stackTrace,
        operation: 'uncaught zone error',
      );

      _runStartupFailureApp();
    },
  );
}

Future<void> _initializeApp() async {
  var startupOperation = 'initialize Firebase';

  try {
    // --------------------------------------------------
    // // 1. Firebase initialization
    // // --------------------------------------------------

    // debugPrint('[Startup] Firebase initialization started');

    // FirebaseApp firebaseApp;

    // if (Firebase.apps.isNotEmpty) {
    //   firebaseApp = Firebase.app();

    //   debugPrint(
    //     '[Startup] Existing Firebase app found: ${firebaseApp.name}',
    //   );
    // } else {
    //   final options = DefaultFirebaseOptions.currentPlatform;

    //   debugPrint(
    //     '[Startup] Platform: ${kIsWeb ? 'Web' : defaultTargetPlatform}',
    //   );

    //   debugPrint(
    //     '[Startup] Firebase project: ${options.projectId}',
    //   );

    //   debugPrint(
    //     '[Startup] Firebase App ID: ${options.appId}',
    //   );

    //   if (options.apiKey.isEmpty ||
    //       options.appId.isEmpty ||
    //       options.projectId.isEmpty ||
    //       options.messagingSenderId.isEmpty) {
    //     throw FirebaseException(
    //       plugin: 'firebase_core',
    //       message: 'Firebase configuration contains missing required values.',
    //     );
    //   }

    //   firebaseApp = await Firebase.initializeApp(
    //     options: options,
    //   );
    // }

    // debugPrint(
    //   '[Startup] Firebase initialized successfully: ${firebaseApp.name}',
    // );

    // --------------------------------------------------
    // 1. Firebase initialization
    // --------------------------------------------------

    startupOperation = 'initialize Firebase';

    debugPrint('[Startup] Firebase initialization started');

    debugPrint(
      '[Startup] Platform: ${kIsWeb ? 'Web' : defaultTargetPlatform}',
    );

    // Resolve Firebase configuration first.
    debugPrint('[Firebase Debug] Resolving Firebase options');

    final options = DefaultFirebaseOptions.currentPlatform;

    debugPrint('[Firebase Debug] Firebase options resolved');
    debugPrint('[Firebase Debug] Project ID: ${options.projectId}');
    debugPrint('[Firebase Debug] App ID: ${options.appId}');
    debugPrint(
      '[Firebase Debug] API key available: ${options.apiKey.isNotEmpty}',
    );

    // Validate required configuration.
    if (options.apiKey.isEmpty ||
        options.appId.isEmpty ||
        options.projectId.isEmpty ||
        options.messagingSenderId.isEmpty) {
      throw FirebaseException(
        plugin: 'firebase_core',
        message: 'Firebase configuration contains missing required values.',
      );
    }

    FirebaseApp firebaseApp;

    if (kIsWeb) {
      // Web: initialize directly instead of accessing Firebase.apps.
      debugPrint(
        '[Firebase Debug] Initializing Firebase directly on Web',
      );

      firebaseApp = await Firebase.initializeApp(
        options: options,
      );

      debugPrint('[Firebase Debug] Web Firebase initialization completed');
    } else {
      // Android / iOS: reuse an existing Firebase app if available.
      debugPrint('[Firebase Debug] Checking existing native Firebase apps');

      final existingApps = Firebase.apps;

      if (existingApps.isNotEmpty) {
        firebaseApp = Firebase.app();

        debugPrint(
          '[Firebase Debug] Existing Firebase app found: ${firebaseApp.name}',
        );
      } else {
        debugPrint('[Firebase Debug] Initializing native Firebase');

        firebaseApp = await Firebase.initializeApp(
          options: options,
        );
      }
    }

    debugPrint(
      '[Startup] Firebase initialized successfully: ${firebaseApp.name}',
    );

    // --------------------------------------------------
    // 2. Screen orientation
    // --------------------------------------------------

    startupOperation = 'set preferred orientation';

    if (!kIsWeb) {
      try {
        debugPrint('[Startup] Setting portrait orientation');

        await SystemChrome.setPreferredOrientations(
          const [
            DeviceOrientation.portraitUp,
          ],
        );

        debugPrint('[Startup] Portrait orientation set');
      } catch (error, stackTrace) {
        _logStartupError(
          error,
          stackTrace,
          operation: startupOperation,
        );
      }
    } else {
      debugPrint(
        '[Startup] Skipping mobile orientation settings on Web',
      );
    }

    // --------------------------------------------------
    // 3. Firebase App Check
    // --------------------------------------------------

    startupOperation = 'activate Firebase App Check';

    debugPrint('[Startup] Firebase App Check activation started');

    await _activateAppCheck();

    debugPrint('[Startup] Firebase App Check activation completed');

    // --------------------------------------------------
    // 4. Hive local storage
    // --------------------------------------------------

    startupOperation = 'initialize local storage';

    debugPrint('[Startup] Hive initialization started');

    await Hive.initFlutter();

    debugPrint('[Startup] Hive initialized');

    await Hive.openBox<bool>(
      StorageKeys.preferencesBox,
    );

    debugPrint('[Startup] Preferences box opened');

    await Hive.openBox<String>(
      StorageKeys.themePreferencesBox,
    );

    debugPrint('[Startup] Theme preferences box opened');

    // --------------------------------------------------
    // 5. Notification initialization
    // --------------------------------------------------

    startupOperation = 'initialize notifications';

    try {
      debugPrint('[Startup] Notification initialization started');

      await NotificationService.instance.initialize();

      debugPrint(
        '[Startup] Notification initialization completed',
      );
    } catch (error, stackTrace) {
      _logStartupError(
        error,
        stackTrace,
        operation: startupOperation,
      );

      // Notification failure should not block app startup.
    }

    // --------------------------------------------------
    // 6. Local cache initialization
    // --------------------------------------------------

    startupOperation = 'initialize local cache';

    debugPrint('[Startup] Local cache initialization started');

    // await CacheService.instance.init();
    try {
      await CacheService.instance.init();
      debugPrint('[Startup] Local cache initialization completed');
    } catch (error, stackTrace) {
      debugPrint('[Startup] Cache initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      // Continue without cache.
    }

    debugPrint('[Startup] Local cache initialization completed');

    // --------------------------------------------------
    // 7. Start application
    // --------------------------------------------------

    debugPrint('[Startup] All initialization completed');

    _runMainApp();
  } catch (error, stackTrace) {
    _logStartupError(
      error,
      stackTrace,
      operation: startupOperation,
    );

    _runStartupFailureApp();
  }
}

// --------------------------------------------------
// Error logging
// --------------------------------------------------

void _logStartupError(
  Object error,
  StackTrace stackTrace, {
  required String operation,
}) {
  debugPrint(
    '[Startup] ERROR during "$operation": $error',
  );

  debugPrintStack(
    stackTrace: stackTrace,
  );

  try {
    ErrorHandler.handle(
      error,
      stackTrace: stackTrace,
      context: 'App startup',
      operation: operation,
    );
  } catch (handlerError, handlerStackTrace) {
    // Do not allow the error handler to hide the original error.
    debugPrint(
      '[Startup] ErrorHandler also failed: $handlerError',
    );

    debugPrintStack(
      stackTrace: handlerStackTrace,
    );
  }
}

// --------------------------------------------------
// Main application
// --------------------------------------------------

void _runMainApp() {
  if (_mainAppStarted) return;

  _mainAppStarted = true;

  debugPrint('[Startup] Launching RDX application');

  runApp(
    const ProviderScope(
      observers: [
        AppErrorProviderObserver(),
      ],
      child: RdxApp(),
    ),
  );
}

// --------------------------------------------------
// Startup failure application
// --------------------------------------------------

void _runStartupFailureApp() {
  if (_mainAppStarted) return;

  _mainAppStarted = true;

  debugPrint('[Startup] Showing startup failure screen');

  runApp(
    _StartupFailureApp(
      onRetry: () async {
        _mainAppStarted = false;

        await _initializeApp();
      },
    ),
  );
}

class _StartupFailureApp extends StatefulWidget {
  const _StartupFailureApp({
    required this.onRetry,
  });

  final Future<void> Function() onRetry;

  @override
  State<_StartupFailureApp> createState() => _StartupFailureAppState();
}

class _StartupFailureAppState extends State<_StartupFailureApp> {
  bool _isRetrying = false;

  Future<void> _retry() async {
    if (_isRetrying) return;

    setState(() {
      _isRetrying = true;
    });

    try {
      await widget.onRetry();
    } catch (error, stackTrace) {
      _logStartupError(
        error,
        stackTrace,
        operation: 'retry startup',
      );
    }

    if (mounted && !_mainAppStarted) {
      setState(() {
        _isRetrying = false;
      });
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
                    'The app could not initialize its services. '
                    'Please check your internet connection '
                    'and try again.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _isRetrying ? null : _retry,
                    child: Text(
                      _isRetrying ? 'Retrying...' : 'Try again',
                    ),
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

// --------------------------------------------------
// Firebase App Check
// --------------------------------------------------

Future<void> _activateAppCheck() async {
  // App Check is intentionally skipped on Web here.
  if (kIsWeb) {
    debugPrint(
      '[AppCheck] Skipping App Check activation on Web',
    );

    return;
  }

  try {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        debugPrint(
          '[AppCheck] Android provider activation requested',
        );

        await FirebaseAppCheck.instance.activate(
          androidProvider: kDebugMode
              ? AndroidProvider.debug
              : AndroidProvider.playIntegrity,
        );

        debugPrint('[AppCheck] Android App Check activated');

        break;

      case TargetPlatform.iOS:
        debugPrint(
          '[AppCheck] Apple provider activation requested',
        );

        await FirebaseAppCheck.instance.activate(
          appleProvider: kDebugMode
              ? AppleProvider.debug
              : AppleProvider.appAttestWithDeviceCheckFallback,
        );

        debugPrint('[AppCheck] Apple App Check activated');

        break;

      default:
        debugPrint(
          '[AppCheck] No App Check provider configured for this platform',
        );

        break;
    }
  } catch (error, stackTrace) {
    _logStartupError(
      error,
      stackTrace,
      operation: 'activate Firebase App Check',
    );

    // App Check activation failure is non-fatal here.
  }
}

// --------------------------------------------------
// RDX application widget
// --------------------------------------------------

class RdxApp extends StatefulWidget {
  const RdxApp({
    super.key,
  });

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

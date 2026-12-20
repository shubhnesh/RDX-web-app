import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../constants/storage_keys.dart';

/// Offline-first snapshot store backed by Hive.
///
/// Each entry is stored as:
/// ```json
/// { "savedAt": <epochMs>, "payload": <json-encodable value> }
/// ```
///
/// Call [CacheService.init] once from `main()` after [Hive.initFlutter].
class CacheService {
  CacheService._();
  static final CacheService instance = CacheService._();

  Box<String>? _box;
  Future<void>? _initializing;

  Future<void> init() async {
    debugPrint('[Cache] init started');
    if (isInitialized) {
      debugPrint('[Cache] init skipped: cache box is already open');
      return;
    }

    final initializing = _initializing;
    if (initializing != null) {
      await initializing;
      return;
    }

    final future = _openCacheBox().then((box) {
      _box = box;
      debugPrint('[Cache] init completed: cache box opened');
    }).whenComplete(() {
      _initializing = null;
    });
    _initializing = future;
    await future;
  }

  Future<Box<String>> _openCacheBox() async {
    try {
      return await Hive.openBox<String>(StorageKeys.cacheBox);
    } on HiveError catch (error) {
      if (!error.message.contains('unknown typeId:')) rethrow;

      // This box contains only rebuildable JSON snapshots, not user settings.
      debugPrint(
        '[Cache] Removing incompatible cached snapshots: ${error.message}',
      );
      await Hive.deleteBoxFromDisk(StorageKeys.cacheBox);
      return Hive.openBox<String>(StorageKeys.cacheBox);
    }
  }

  bool get isInitialized =>
      (_box != null && _box!.isOpen) || Hive.isBoxOpen(StorageKeys.cacheBox);

  Box<String>? get _safeBox {
    if (_box != null && _box!.isOpen) return _box;
    if (Hive.isBoxOpen(StorageKeys.cacheBox)) {
      final box = Hive.box<String>(StorageKeys.cacheBox);
      _box = box;
      return box;
    }
    return null;
  }

  /// Writes [payload] (must be JSON-encodable) under [key].
  Future<void> put(String key, Object? payload) async {
    await init();
    final encoded = jsonEncode({
      'savedAt': DateTime.now().millisecondsSinceEpoch,
      'payload': payload,
    });
    await _safeBox?.put(key, encoded);
  }

  /// Returns the raw payload if present, otherwise `null`.
  dynamic getPayload(String key) {
    final box = _safeBox;
    if (box == null) return null;
    final raw = box.get(key);
    if (raw == null) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map['payload'];
    } catch (_) {
      return null;
    }
  }

  /// Returns the time the entry was saved, if any.
  DateTime? savedAt(String key) {
    final box = _safeBox;
    if (box == null) return null;
    final raw = box.get(key);
    if (raw == null) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final ms = map['savedAt'];
      if (ms is int) return DateTime.fromMillisecondsSinceEpoch(ms);
      if (ms is num) return DateTime.fromMillisecondsSinceEpoch(ms.toInt());
      return null;
    } catch (_) {
      return null;
    }
  }

  /// True when an entry exists and is younger than [ttl].
  bool isFresh(String key, Duration ttl) {
    final at = savedAt(key);
    if (at == null) return false;
    return DateTime.now().difference(at) <= ttl;
  }

  bool has(String key) => _safeBox?.containsKey(key) ?? false;

  Future<void> remove(String key) async {
    await init();
    await _safeBox?.delete(key);
  }

  /// Emits the cached snapshot first, then keeps it synchronized with [source].
  ///
  /// The cache is only a fast/offline starting point; it never suppresses the
  /// source stream, so remote changes can update active consumers immediately.
  Stream<T> watch<T>({
    required String key,
    required Stream<T> source,
    required T Function(dynamic payload) decode,
    required Object? Function(T value) encode,
  }) async* {
    final cached = getPayload(key);
    if (cached != null) {
      try {
        yield decode(cached);
      } catch (_) {
        // A corrupt cache entry must not prevent the live source from loading.
      }
    }

    await for (final value in source) {
      try {
        await put(key, encode(value));
      } catch (_) {
        // Cache failures must not interrupt live data delivery.
      }
      yield value;
    }
  }

  Future<void> removeWhere(bool Function(String key) test) async {
    await init();
    final box = _safeBox;
    if (box == null) return;
    final keys = box.keys.cast<String>().where(test).toList();
    for (final key in keys) {
      await box.delete(key);
    }
  }

  Future<void> clear() async {
    await init();
    await _safeBox?.clear();
  }

  /// Cache-aside helper:
  /// 1. Return fresh cache immediately when available.
  /// 2. Otherwise try [fetch], write result, return it.
  /// 3. On network failure, fall back to any (even stale) cache.
  Future<T> getOrFetch<T>({
    required String key,
    required Duration ttl,
    required Future<T> Function() fetch,
    required T Function(dynamic payload) decode,
    required Object? Function(T value) encode,
  }) async {
    if (isFresh(key, ttl)) {
      final cached = getPayload(key);
      if (cached != null) {
        try {
          return decode(cached);
        } catch (_) {
          // Corrupt entry — fall through to network.
        }
      }
    }

    try {
      final value = await fetch();
      try {
        await put(key, encode(value));
      } catch (_) {
        // Cache write failures must not break the UI.
      }
      return value;
    } catch (error) {
      final cached = getPayload(key);
      if (cached != null) {
        try {
          return decode(cached);
        } catch (_) {
          // Ignore decode errors and rethrow original.
        }
      }
      rethrow;
    }
  }
}

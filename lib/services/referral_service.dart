import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/cache/cache_keys.dart';
import '../core/cache/cache_service.dart';
import '../models/referral_models.dart';

class ReferralService {
  ReferralService({
    FirebaseAuth? auth,
    FirebaseFunctions? functions,
    CacheService? cache,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _functions = functions ??
            FirebaseFunctions.instanceFor(
              app: (auth ?? FirebaseAuth.instance).app,
              region: 'us-central1',
            ),
        _cache = cache ?? CacheService.instance;

  final FirebaseAuth _auth;
  final FirebaseFunctions _functions;
  final CacheService _cache;

  bool get hasFreshOverviewCache {
    final uid = _auth.currentUser?.uid;
    return uid != null &&
        _cache.isFresh(
          CacheKeys.referralOverview(uid),
          CacheTtl.referralOverview,
        );
  }

  Future<ReferralOverview> getOverview({
    String? cursor,
    int pageSize = 20,
    bool forceRefresh = false,
  }) async {
    final uid = _requireSignedIn();

    // Pagination pages are always fetched live — only the first page is cached.
    if (cursor != null && cursor.isNotEmpty) {
      return _fetchOverview(cursor: cursor, pageSize: pageSize);
    }

    final key = CacheKeys.referralOverview(uid);
    if (forceRefresh) {
      ReferralOverview overview;
      try {
        overview = await _fetchOverview(pageSize: pageSize);
      } catch (error, stackTrace) {
        final cached = _cache.getPayload(key);
        if (cached == null) rethrow;
        try {
          return ReferralOverview.fromJson(
            Map<String, dynamic>.from(cached as Map),
          );
        } catch (_) {
          Error.throwWithStackTrace(error, stackTrace);
        }
      }

      try {
        await _cache.put(key, overview.toJson());
      } catch (_) {
        // A cache write failure must not discard a successful server response.
      }
      return overview;
    }

    return _cache.getOrFetch<ReferralOverview>(
      key: key,
      ttl: CacheTtl.referralOverview,
      fetch: () => _fetchOverview(pageSize: pageSize),
      encode: (overview) => overview.toJson(),
      decode: (payload) {
        final map = Map<String, dynamic>.from(payload as Map);
        return ReferralOverview.fromJson(map);
      },
    );
  }

  Future<ReferralOverview> _fetchOverview({
    String? cursor,
    int pageSize = 20,
  }) async {
    final result = await _functions.httpsCallable('getReferralOverview').call({
      'page_size': pageSize,
      if (cursor != null) 'cursor': cursor,
    });
    final data = result.data;
    if (data is! Map) {
      throw StateError('Referral service returned an invalid response.');
    }
    return ReferralOverview.fromJson(Map<String, dynamic>.from(data));
  }

  Future<ReferralApplyResult> applyCode(String code) async {
    final uid = _requireSignedIn();
    final result = await _functions.httpsCallable('applyReferralCode').call({
      'code': code.trim(),
    });
    final data = result.data;
    if (data is! Map || data['ok'] != true) {
      throw StateError('Referral service returned an invalid response.');
    }
    // Referral state changed — drop the cached overview so the next load is fresh.
    await _cache.remove(CacheKeys.referralOverview(uid));
    return ReferralApplyResult.fromJson(Map<String, dynamic>.from(data));
  }

  Future<void> completeOpportunity() async {
    final uid = _requireSignedIn();
    final result =
        await _functions.httpsCallable('completeReferralOpportunity').call();
    final data = result.data;
    if (data is! Map || data['ok'] != true) {
      throw StateError('Referral service returned an invalid response.');
    }
    await _cache.remove(CacheKeys.referralOverview(uid));
  }

  Future<void> invalidateOverviewCache() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    await _cache.remove(CacheKeys.referralOverview(uid));
  }

  String _requireSignedIn() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('Sign in to use referrals.');
    }
    return uid;
  }
}

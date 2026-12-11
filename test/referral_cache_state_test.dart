import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/referral_models.dart';
import 'package:rdx_app/providers/referral_provider.dart';
import 'package:rdx_app/services/referral_service.dart';

class _MemoryReferralService implements ReferralService {
  int overviewRequests = 0;
  ReferralOverview? cachedValue;
  Completer<ReferralOverview>? overviewCompleter;
  final ReferralOverview overview = const ReferralOverview(
    enabled: true,
    referralCode: 'RDX123',
    benefits: ReferralBenefits(
      referrerPoints: 100,
      referredPoints: 50,
      description: '',
    ),
    appLink: null,
    canApply: true,
    opportunityOpen: true,
    eligibilityReason: null,
    appliedReferral: null,
    history: [],
    nextCursor: null,
  );

  @override
  bool get hasFreshOverviewCache => _isCacheFresh;

  @override
  ReferralOverview? get cachedOverview => cachedValue;

  bool _isCacheFresh = false;

  @override
  Future<ReferralOverview> getOverview({
    String? cursor,
    int pageSize = 20,
    bool forceRefresh = false,
  }) async {
    overviewRequests++;
    _isCacheFresh = true;
    final completer = overviewCompleter;
    if (completer != null) return completer.future;
    return overview;
  }

  @override
  Future<ReferralApplyResult> applyCode(String code) async =>
      throw UnimplementedError();

  @override
  Future<void> cacheOverview(ReferralOverview overview) async {}

  @override
  Future<void> completeOpportunity() async => throw UnimplementedError();

  @override
  Future<void> invalidateOverviewCache() async {}
}

void main() {
  test('keeps overview between visits and reloads only when forced', () async {
    final service = _MemoryReferralService();
    final controller = ReferralController(service);
    controller.setActiveUser('user-1');

    await controller.load();
    await controller.load();

    expect(service.overviewRequests, 1);
    expect(controller.state.overview, service.overview);

    await controller.load(forceRefresh: true);
    expect(service.overviewRequests, 2);

    controller.setActiveUser('user-2');
    expect(controller.state.overview, isNull);
    controller.dispose();
  });

  test('shows stale cached overview while refreshing', () async {
    final service = _MemoryReferralService();
    service.cachedValue = service.overview;
    service.overviewCompleter = Completer<ReferralOverview>();
    final controller = ReferralController(service);
    controller.setActiveUser('user-1');

    final loading = controller.load();

    expect(controller.state.overview, isNotNull);
    expect(controller.state.isRefreshing, isTrue);

    service.overviewCompleter!.complete(service.overview);
    await loading;

    expect(controller.state.overview, service.overview);
    expect(controller.state.isRefreshing, isFalse);
    controller.dispose();
  });
}

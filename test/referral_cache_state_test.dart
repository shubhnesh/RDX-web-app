import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/referral_models.dart';
import 'package:rdx_app/providers/referral_provider.dart';
import 'package:rdx_app/services/referral_service.dart';

class _MemoryReferralService implements ReferralService {
  int overviewRequests = 0;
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

  bool _isCacheFresh = false;

  @override
  Future<ReferralOverview> getOverview({
    String? cursor,
    int pageSize = 20,
    bool forceRefresh = false,
  }) async {
    overviewRequests++;
    _isCacheFresh = true;
    return overview;
  }

  @override
  Future<ReferralApplyResult> applyCode(String code) async =>
      throw UnimplementedError();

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
}

import 'package:citizentest/core/ads/ad_contract.dart';

AdService createAdService() => _UnsupportedAdService();

class _UnsupportedAdService implements AdService {
  @override
  Future<void> initialize() async {}

  @override
  Future<bool> showInterstitial(AdPlacement placement) async => false;

  @override
  Future<void> showPrivacyOptions() async {}

  @override
  void dispose() {}
}

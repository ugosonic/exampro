import 'package:citizentest/core/ads/ad_contract.dart';
import 'package:citizentest/core/ads/ad_service_stub.dart'
    if (dart.library.io) 'package:citizentest/core/ads/ad_service_mobile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

export 'package:citizentest/core/ads/ad_contract.dart';

final adServiceProvider = Provider<AdService>((ref) {
  final service = createAdService();
  ref.onDispose(service.dispose);
  return service;
});

final adsBootstrapProvider = FutureProvider<void>((ref) async {
  await ref.watch(adServiceProvider).initialize();
});

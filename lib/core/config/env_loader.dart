import 'package:exampro/core/config/env.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const productionApiOrigin = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://citizentest.zenovtech.com',
);
final envLoaderProvider = FutureProvider<EnvConfig>(
  (ref) async => const EnvConfig(
    apiBaseUrl: productionApiOrigin,
    environment: 'production',
    analyticsEnabled: false,
    featureLeaderboard: false,
    jwtAudience: 'exampro-mobile',
    jwtIssuer: 'exampro-auth',
  ),
);

import 'package:citizentest/core/config/env.dart';
import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _productionApiOrigin = 'https://citizentest.zenovtech.com';

final envLoaderProvider = FutureProvider<EnvConfig>((ref) async {
  const apiBaseUrlOverride = String.fromEnvironment('API_BASE_URL');
  const environmentOverride = String.fromEnvironment('ENVIRONMENT');
  const analyticsEnabled = bool.fromEnvironment(
    'ANALYTICS_ENABLED',
    defaultValue: false,
  );
  const featureLeaderboard = bool.fromEnvironment(
    'FEATURE_LEADERBOARD',
    defaultValue: false,
  );

  final resolvedApiBaseUrl = _resolveApiBaseUrl(apiBaseUrlOverride);
  return EnvConfig(
    apiBaseUrl: resolvedApiBaseUrl,
    environment: environmentOverride.isNotEmpty
        ? environmentOverride
        : 'production',
    analyticsEnabled: analyticsEnabled,
    featureLeaderboard: featureLeaderboard,
  );
});

String _resolveApiBaseUrl(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return _productionApiOrigin;

  final parsed = Uri.tryParse(value);
  if (parsed == null || parsed.scheme.isEmpty || parsed.host.isEmpty) {
    throw StateError('API_BASE_URL must be an absolute HTTP(S) URL.');
  }

  final host = parsed.host.toLowerCase();
  final isLoopback =
      host == 'localhost' || host == '127.0.0.1' || host == '::1';

  if (kReleaseMode && (parsed.scheme != 'https' || isLoopback)) {
    throw StateError('Release builds require a public HTTPS API_BASE_URL.');
  }

  if (kIsWeb && isLoopback && parsed.host != Uri.base.host) {
    return _withoutTrailingSlash(
      parsed.replace(host: Uri.base.host).toString(),
    );
  }

  return _withoutTrailingSlash(parsed.toString());
}

String _withoutTrailingSlash(String url) {
  if (url.endsWith('/')) return url.substring(0, url.length - 1);
  return url;
}

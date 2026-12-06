import 'package:dio/dio.dart';
import 'package:citizentest/core/config/env_loader.dart';
import 'package:citizentest/core/network/dio_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SyncApi {
  final Dio _dio;
  SyncApi(this._dio);

  Future<Map<String, dynamic>> snapshot() async {
    final res = await _dio.get('/sync/snapshot');
    final raw = (res.data is Map) ? (res.data as Map) : <String, dynamic>{};
    return Map<String, dynamic>.from(raw);
  }

  Future<String> version() async {
    final res = await _dio.get('/sync/version');
    return (res.data is Map)
        ? ((res.data['version'] ?? '').toString())
        : res.data.toString();
  }

  // HTTP progress endpoints
  Future<void> upsertUserProgress(
    String email,
    Map<String, dynamic> data,
  ) async {
    await _dio.post(
      '/sync/user-progress',
      data: {'email': email, 'data': data},
    );
  }

  Future<Map<String, dynamic>> fetchUserProgress(String email) async {
    final res = await _dio.get(
      '/sync/user-progress',
      queryParameters: {'email': email},
    );
    final raw = (res.data is Map) ? (res.data as Map) : <String, dynamic>{};
    return Map<String, dynamic>.from(raw);
  }
}

class DisabledSyncApi extends SyncApi {
  DisabledSyncApi() : super(Dio());

  @override
  Future<Map<String, dynamic>> snapshot() async {
    throw StateError(
      'Sync API is disabled because API_BASE_URL is not configured.',
    );
  }

  @override
  Future<String> version() async => '';

  @override
  Future<void> upsertUserProgress(
    String email,
    Map<String, dynamic> data,
  ) async {}

  @override
  Future<Map<String, dynamic>> fetchUserProgress(String email) async =>
      <String, dynamic>{};
}

final syncApiProvider = Provider<SyncApi>((ref) {
  final env = ref
      .watch(envLoaderProvider)
      .maybeWhen(data: (e) => e, orElse: () => null);
  if (env == null || env.apiBaseUrl.isEmpty) {
    return DisabledSyncApi();
  }
  return SyncApi(ref.watch(dioProvider));
});

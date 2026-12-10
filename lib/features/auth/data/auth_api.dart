import 'package:dio/dio.dart';
import 'package:exampro/core/network/dio_client.dart';
import 'package:exampro/features/auth/domain/models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:exampro/core/auth/token_store.dart';

abstract class AuthApi {
  Future<Tokens> signIn({required String email, required String password});
  Future<User> me();
  Future<Tokens> refresh({required String refreshToken});
  Future<Tokens> register({required String email, required String password});
  Future<void> requestPasswordReset(String email);
}

class AuthApiImpl implements AuthApi {
  final Dio _dio;
  final TokenStore _store;
  AuthApiImpl(this._dio, this._store);

  @override
  Future<Tokens> signIn({
    required String email,
    required String password,
  }) async {
    final res = await _dio.post(
      '/auth/sign-in',
      data: {'email': email, 'password': password},
    );
    return Tokens.fromJson(res.data as Map<String, dynamic>);
  }

  @override
  Future<User> me() async {
    final token = await _store.getAccessToken();
    final res = await _dio.get(
      '/auth/me',
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
    return User.fromJson(res.data as Map<String, dynamic>);
  }

  @override
  Future<Tokens> refresh({required String refreshToken}) async {
    final res = await _dio.post(
      '/auth/refresh',
      data: {'refresh': refreshToken},
    );
    return Tokens.fromJson(res.data as Map<String, dynamic>);
  }

  @override
  Future<Tokens> register({
    required String email,
    required String password,
  }) async {
    final res = await _dio.post(
      '/auth/register',
      data: {'email': email, 'password': password},
    );
    return Tokens.fromJson(res.data as Map<String, dynamic>);
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    await _dio.post('/auth/forgot-password', data: {'email': email});
  }
}

// Simple mock for local development
class AuthApiMock implements AuthApi {
  @override
  Future<Tokens> register({required String email, required String password}) =>
      signIn(email: email, password: password);
  @override
  Future<void> requestPasswordReset(String email) async {}
  @override
  Future<Tokens> signIn({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    return const Tokens(
      access: 'mock-access-token',
      refresh: 'mock-refresh-token',
    );
  }

  @override
  Future<User> me() async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return const User(id: 'u_1', email: 'demo@example.com', role: 'user');
  }

  @override
  Future<Tokens> refresh({required String refreshToken}) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return const Tokens(
      access: 'mock-access-token-ref',
      refresh: 'mock-refresh-token-ref',
    );
  }
}

final authApiProvider = Provider<AuthApi>((ref) {
  // Use separate raw dio to avoid interceptor cycles
  final dio = ref.watch(authDioProvider);
  return AuthApiImpl(dio, ref.watch(tokenStoreProvider));
  // return AuthApiMock();
});

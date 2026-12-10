import 'package:exampro/core/auth/token_store.dart';
import 'package:exampro/features/auth/data/auth_api.dart';
import 'package:exampro/features/auth/domain/models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:convert';
import 'package:exampro/core/storage/secure_storage.dart';

class AuthRepository {
  final AuthApi _api;
  final TokenStore _tokenStore;
  AuthRepository(this._api, this._tokenStore);

  Future<User> signIn(String email, String password) async {
    final tokens = await _api.signIn(email: email, password: password);
    await _tokenStore.save(
      TokenBundle(accessToken: tokens.access, refreshToken: tokens.refresh),
    );
    final user = await _api.me();
    await SecureStore().write('uk_cached_user', jsonEncode(user.toJson()));
    return user;
  }

  Future<User> register(String email, String password) async {
    final tokens = await _api.register(email: email, password: password);
    await _tokenStore.save(
      TokenBundle(accessToken: tokens.access, refreshToken: tokens.refresh),
    );
    final user = await _api.me();
    await SecureStore().write('uk_cached_user', jsonEncode(user.toJson()));
    return user;
  }

  Future<void> requestPasswordReset(String email) =>
      _api.requestPasswordReset(email);

  Future<User> me() => _api.me();
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final api = ref.watch(authApiProvider);
  final store = ref.watch(tokenStoreProvider);
  return AuthRepository(api, store);
});

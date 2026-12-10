import 'dart:convert';
import 'package:exampro/core/auth/token_store.dart';
import 'package:exampro/core/storage/secure_storage.dart';
import 'package:exampro/core/offline/practice_progress.dart';
import 'package:exampro/features/auth/application/auth_session.dart';
import 'package:exampro/features/auth/domain/models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Restore the cached identity without a network request or clearing tokens offline.
final sessionInitializerProvider = FutureProvider<void>((ref) async {
  final tokens = ref.read(tokenStoreProvider);
  final controller = ref.read(practiceProgressProvider.notifier);
  await controller.ready;
  if (!ref.read(practiceProgressProvider).hasValue) return;
  if (await tokens.hasTokens()) {
    final raw = await SecureStore().read('uk_cached_user');
    if (raw != null) {
      final user = User.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
      await controller.activateAccount(user.email);
      ref.read(currentUserProvider.notifier).state = user;
      return;
    }
  }
  await controller.activateAccount(null);
});

import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:exampro/core/auth/token_store.dart';
import 'package:exampro/core/config/env_loader.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:exampro/core/network/dio_client.dart';
import 'package:exampro/core/offline/question_bank.dart';
import 'package:exampro/core/offline/practice_progress.dart';
import 'package:exampro/features/auth/application/auth_session.dart';

class SyncService {
  final Ref ref;
  SyncService(this.ref);
  Future<void> syncAll() async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      throw StateError('Sign in to update your progress online.');
    }
    final controller = ref.read(practiceProgressProvider.notifier);
    await controller.ready;
    if (controller.value.scope != user.email.trim().toLowerCase()) {
      throw StateError('Account progress is still opening.');
    }
    final scope = user.email.trim().toLowerCase();
    void checkAccount() {
      if (controller.value.scope != scope ||
          ref.read(currentUserProvider)?.email.trim().toLowerCase() != scope) {
        throw StateError('Account changed during sync. Please try again.');
      }
    }

    // Bind the entire operation to one account's credential. Do not let a
    // later sign-in change the Authorization header on an in-flight backup.
    final token = await ref.read(tokenStoreProvider).getAccessToken();
    checkAccount();
    if (token == null) throw StateError('Please sign in again.');
    await ref.read(envLoaderProvider.future);
    checkAccount();
    final dio = ref.read(authDioProvider);
    final options = Options(headers: {'Authorization': 'Bearer $token'});
    final bank = await ref.read(questionBankProvider.future);
    checkAccount();
    final response = await dio.get('/sync/user-progress', options: options);
    checkAccount();
    final remote = Map<String, dynamic>.from(response.data as Map);
    await controller.mergeRemote(remote, bank);
    checkAccount();
    // Only completed attempts are uploaded. Active answers and resume positions
    // remain encrypted locally, with no network request on the practice path.
    final sessions = controller.value.sessions
        .where((s) => s.complete && s.examId != 0 && s.archivedPercent == null)
        .toList();
    final attempts = <Map<String, dynamic>>[],
        answers = <Map<String, dynamic>>[];
    for (final s in sessions) {
      final correct = s.questionIds
          .where((id) => bank.byId[id]?.isCorrect(s.answers[id] ?? []) ?? false)
          .length;
      final percent = (correct * 100 / s.questionIds.length).round();
      attempts.add({
        'id': s.id,
        'exam_id': s.examId,
        'mode': s.mode,
        'started_at': s.startedAt.toIso8601String(),
        'ended_at': s.endedAt?.toIso8601String(),
        'score': correct,
        'score_percent': percent,
        'grade_label': correct / s.questionIds.length >= .75
            ? 'Pass'
            : 'Keep practising',
      });
      for (final e in s.answers.entries) {
        final q = bank.byId[e.key];
        if (q == null) continue;
        answers.add({
          'attempt_id': s.id,
          'question_id': q.id,
          'selected': jsonEncode(
            e.value
                .map(
                  (i) => q.optionIds.length == q.options.length
                      ? q.optionIds[i]
                      : i,
                )
                .toList(),
          ),
          'time_ms': 0,
          'is_correct': q.isCorrect(e.value),
          'points': q.isCorrect(e.value) ? 1 : 0,
        });
      }
    }
    await dio.post(
      '/sync/user-progress',
      options: options,
      data: {
        'email': user.email,
        'data': {
          'attempts': attempts,
          'answers': answers,
          'saved': [
            for (final id in controller.value.saved)
              if (bank.byId[id]?.optionIds.isNotEmpty ?? false)
                {
                  'question_id': id,
                  'created_at': DateTime.now().toUtc().toIso8601String(),
                },
          ],
        },
      },
    );
    checkAccount();
    await controller.recordSync();
  }
}

final syncServiceProvider = Provider<SyncService>((ref) => SyncService(ref));

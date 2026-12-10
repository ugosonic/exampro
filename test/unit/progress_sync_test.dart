import 'package:exampro/core/purchases/purchase_controller.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:exampro/core/network/dio_client.dart';
import 'package:exampro/core/offline/question_bank.dart';
import 'package:exampro/core/offline/practice_progress.dart';
import 'package:exampro/core/sync/sync_service.dart';
import 'package:exampro/core/auth/token_store.dart';
import 'package:exampro/core/storage/secure_storage.dart';
import 'package:exampro/features/auth/application/auth_session.dart';
import 'package:exampro/features/auth/domain/models.dart';
import 'offline_practice_test.dart' show MemoryStorage;

class ProgressAdapter implements HttpClientAdapter {
  Map<String, dynamic>? posted;
  bool fail = false;
  Map<String, dynamic> remote = {'attempts': [], 'answers': [], 'saved': []};
  Future<void> Function()? onGet;
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.method == 'GET') {
      await onGet?.call();
      return ResponseBody.fromString(
        jsonEncode(remote),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    posted = Map<String, dynamic>.from(options.data as Map);
    return ResponseBody.fromString(
      fail ? '{"error":"offline"}' : '{"ok":true}',
      fail ? 503 : 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

class TestTokens extends TokenStore {
  TestTokens() : super(SecureStore());
  @override
  Future<String?> getAccessToken() async => 'test-token';
}

void main() {
  test(
    'profile sync uses existing contract, backs up finished results and keeps active tests local',
    () async {
      final adapter = ProgressAdapter(),
          dio = Dio(BaseOptions(baseUrl: 'https://test.invalid'));
      dio.httpClientAdapter = adapter;
      final bank = QuestionBank(
        const [
          UkQuestion(
            id: 10,
            text: 'Question',
            options: ['A', 'B'],
            answers: [1],
            explanation: 'B',
            topic: 'UK',
            optionIds: [100, 101],
          ),
        ],
        const [
          UkExam(id: 7, title: 'UK test', topic: 'UK', questionIds: [10]),
        ],
      );
      final container = ProviderContainer(
        overrides: [
          fullAccessProvider.overrideWithValue(false),
          progressStorageProvider.overrideWithValue(MemoryStorage()),
          questionBankProvider.overrideWith((ref) async => bank),
          authDioProvider.overrideWithValue(dio),
          tokenStoreProvider.overrideWithValue(TestTokens()),
        ],
      );
      addTearDown(container.dispose);
      final ctrl = container.read(practiceProgressProvider.notifier);
      await ctrl.ready;
      await ctrl.activateAccount('learner@example.com');
      container.read(currentUserProvider.notifier).state = const User(
        id: '1',
        email: 'learner@example.com',
        role: 'user',
      );
      await ctrl.start(examId: 7, title: 'UK test', questionIds: [10]);
      final id = ctrl.value.active!.id;
      await ctrl.select(id, 10, [1]);
      await ctrl.finish(id);
      await ctrl.start(examId: 7, title: 'In progress', questionIds: [10]);
      adapter.remote = {
        'attempts': [
          {
            'id': 55,
            'exam_id': 7,
            'mode': 'practice',
            'started_at': '2026-01-01T10:00:00Z',
            'ended_at': '2026-01-01T10:10:00Z',
            'score_percent': 85,
            'score': 20,
          },
        ],
        'answers': [],
        'saved': [],
      };
      await container.read(syncServiceProvider).syncAll();
      expect(
        ctrl.value.sessions.firstWhere((s) => s.id == 55).archivedPercent,
        85,
      );
      final payload = adapter.posted!['data'] as Map;
      expect(payload['attempts'], hasLength(1));
      expect(payload['attempts'][0]['score_percent'], 100);
      expect(payload['answers'][0]['selected'], '[101]');
      expect(ctrl.value.active, isNotNull);
      expect(ctrl.value.lastSynced, isNotNull);
      final synced = ctrl.value.lastSynced;
      adapter.fail = true;
      await expectLater(
        container.read(syncServiceProvider).syncAll(),
        throwsA(isA<DioException>()),
      );
      expect(ctrl.value.lastSynced, synced);
      expect(ctrl.value.active, isNotNull);
      adapter.fail = false;
      adapter.posted = null;
      adapter.onGet = () => ctrl.activateAccount('other@example.com');
      await expectLater(
        container.read(syncServiceProvider).syncAll(),
        throwsStateError,
      );
      expect(adapter.posted, isNull);
      expect(ctrl.value.scope, 'other@example.com');
      expect(ctrl.value.sessions, isEmpty);
    },
  );
}

import 'package:exampro/core/purchases/content_access.dart';
import 'dart:convert';
import 'dart:async';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:exampro/core/offline/progress_store.dart';
import 'package:exampro/core/offline/question_bank.dart';

class PracticeSession {
  final int id, examId, index;
  final String title, mode;
  final List<int> questionIds;
  final Map<int, List<int>> answers;
  final Map<int, DateTime> reviewedAt;
  final Set<int> checked;
  final DateTime startedAt;
  final DateTime? endedAt, deadline;
  final int? archivedPercent, archivedCorrect;
  const PracticeSession({
    required this.id,
    required this.examId,
    required this.title,
    required this.mode,
    required this.questionIds,
    required this.startedAt,
    this.answers = const {},
    this.reviewedAt = const {},
    this.checked = const {},
    this.index = 0,
    this.endedAt,
    this.deadline,
    this.archivedPercent,
    this.archivedCorrect,
  });
  bool get complete => endedAt != null;
  PracticeSession copy({
    int? index,
    Map<int, List<int>>? answers,
    Map<int, DateTime>? reviewedAt,
    Set<int>? checked,
    DateTime? endedAt,
  }) => PracticeSession(
    id: id,
    examId: examId,
    title: title,
    mode: mode,
    questionIds: questionIds,
    startedAt: startedAt,
    deadline: deadline,
    index: index ?? this.index,
    answers: answers ?? this.answers,
    reviewedAt: reviewedAt ?? this.reviewedAt,
    checked: checked ?? this.checked,
    endedAt: endedAt ?? this.endedAt,
    archivedPercent: archivedPercent,
    archivedCorrect: archivedCorrect,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'examId': examId,
    'title': title,
    'mode': mode,
    'questionIds': questionIds,
    'startedAt': startedAt.toIso8601String(),
    'endedAt': endedAt?.toIso8601String(),
    'deadline': deadline?.toIso8601String(),
    'index': index,
    'answers': {for (final e in answers.entries) '${e.key}': e.value},
    'checked': checked.toList(),
    'reviewedAt': {
      for (final e in reviewedAt.entries)
        e.key.toString(): e.value.toIso8601String(),
    },
    'archivedPercent': archivedPercent,
    'archivedCorrect': archivedCorrect,
  };
  factory PracticeSession.fromJson(Map<String, dynamic> j) => PracticeSession(
    id: j['id'] as int,
    examId: j['examId'] as int,
    title: j['title'] as String,
    mode: j['mode'] as String,
    questionIds: List<int>.from(j['questionIds'] as List),
    startedAt: DateTime.parse(j['startedAt'] as String),
    endedAt: j['endedAt'] == null
        ? null
        : DateTime.parse(j['endedAt'] as String),
    deadline: j['deadline'] == null
        ? null
        : DateTime.parse(j['deadline'] as String),
    index: j['index'] as int? ?? 0,
    answers: {
      for (final e in (j['answers'] as Map? ?? {}).entries)
        int.parse(e.key.toString()): List<int>.from(e.value as List),
    },
    checked: Set<int>.from(j['checked'] as List? ?? []),
    reviewedAt: {
      for (final e in (j['reviewedAt'] as Map? ?? {}).entries)
        if (DateTime.tryParse(e.value.toString()) != null)
          int.parse(e.key.toString()): DateTime.parse(e.value.toString()),
    },
    archivedPercent: j['archivedPercent'] as int?,
    archivedCorrect: j['archivedCorrect'] as int?,
  );
}

class PracticeProgress {
  final List<PracticeSession> sessions;
  final Set<int> saved;
  final String scope;
  final DateTime? lastSynced;
  const PracticeProgress({
    this.sessions = const [],
    this.saved = const {},
    this.scope = 'guest',
    this.lastSynced,
  });
  PracticeSession? get active {
    for (final s in sessions.reversed) {
      if (!s.complete) return s;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
    'sessions': sessions.map((s) => s.toJson()).toList(),
    'saved': saved.toList(),
    'lastSynced': lastSynced?.toIso8601String(),
  };
  factory PracticeProgress.fromJson(Map<String, dynamic> j, String scope) =>
      PracticeProgress(
        scope: scope,
        sessions: (j['sessions'] as List? ?? [])
            .map(
              (s) =>
                  PracticeSession.fromJson(Map<String, dynamic>.from(s as Map)),
            )
            .toList(),
        saved: Set<int>.from(j['saved'] as List? ?? []),
        lastSynced: j['lastSynced'] == null
            ? null
            : DateTime.parse(j['lastSynced'] as String),
      );
}

final progressStorageProvider = Provider<ProgressStorage>(
  (ref) => EncryptedProgressStorage(),
);
final practiceProgressProvider =
    StateNotifierProvider<PracticeController, AsyncValue<PracticeProgress>>(
      (ref) => PracticeController(
        ref.watch(progressStorageProvider),
        authorize: (examId, ids) async {
          await ref.read(questionBankProvider.future);
          return ref.read(contentAccessProvider)?.canStart(examId, ids) == true;
        },
      ),
    );

class PracticeController extends StateNotifier<AsyncValue<PracticeProgress>> {
  final ProgressStorage storage;
  final Future<bool> Function(int, List<int>)? authorize;
  Map<String, dynamic> _root = {};
  Future<void> _writes = Future.value();
  int _revision = 0;
  late final Future<void> ready;
  PracticeController(this.storage, {this.authorize})
    : super(const AsyncLoading()) {
    ready = _load();
  }
  PracticeProgress get value => state.requireValue;
  Future<void> _load() async {
    try {
      _root = await storage.load();
      final scope = _root['active'] as String? ?? 'guest';
      final scopes = Map<String, dynamic>.from(_root['scopes'] as Map? ?? {});
      if (mounted) {
        state = AsyncData(
          PracticeProgress.fromJson(
            Map<String, dynamic>.from(scopes[scope] as Map? ?? {}),
            scope,
          ),
        );
      }
    } catch (e, st) {
      if (mounted) state = AsyncError(e, st);
    }
  }

  Future<void> retry() async {
    state = const AsyncLoading();
    await _load();
  }

  Future<void> _commit(
    PracticeProgress progress, {
    bool claimGuest = false,
  }) async {
    final previousState = state;
    final previousRoot = _root;
    final revision = ++_revision;
    if (claimGuest) _root = {..._root, 'guestClaimed': true};
    final scopes = Map<String, dynamic>.from(_root['scopes'] as Map? ?? {});
    scopes[progress.scope] = progress.toJson();
    _root = {..._root, 'active': progress.scope, 'scopes': scopes};
    // Capture immutable JSON before queueing. Serial writes prevent older saves
    // from overwriting a newer answer when the user taps quickly.
    final snapshot = Map<String, dynamic>.from(_root);
    state = AsyncData(progress);
    final write = _writes.then((_) => storage.save(snapshot));
    _writes = write.catchError((Object _) {});
    try {
      await write;
    } catch (e) {
      // Do not show an answer or result as saved after a failed disk write.
      // A later queued save includes the complete snapshot and takes priority.
      if (mounted && revision == _revision) {
        _root = previousRoot;
        state = previousState;
      }
      rethrow;
    }
  }

  Future<void> flush() => _writes;
  Future<void> activateAccount(String? email) async {
    await ready;
    final scope = email?.trim().toLowerCase() ?? 'guest';
    if (value.scope == scope) return;
    final scopes = Map<String, dynamic>.from(_root['scopes'] as Map? ?? {});
    var raw = Map<String, dynamic>.from(scopes[scope] as Map? ?? {});
    var claimGuest = false;
    if (scope != 'guest' &&
        raw.isEmpty &&
        value.scope == 'guest' &&
        _root['guestClaimed'] != true) {
      raw = value.toJson();
      claimGuest = true;
    }
    await _commit(
      PracticeProgress.fromJson(raw, scope),
      claimGuest: claimGuest,
    );
  }

  Future<void> start({
    required int examId,
    required String title,
    required List<int> questionIds,
    bool timed = false,
  }) async {
    if (questionIds.isEmpty) throw StateError('No questions available');
    if (authorize != null && !await authorize!(examId, questionIds)) {
      throw StateError('Unlock required for this test.');
    }
    final now = DateTime.now().toUtc();
    var id = Random.secure().nextInt(2000000000) + 1;
    while (value.sessions.any((s) => s.id == id)) {
      id = Random.secure().nextInt(2000000000) + 1;
    }
    final session = PracticeSession(
      id: id,
      examId: examId,
      title: title,
      mode: timed ? 'mock' : 'practice',
      questionIds: questionIds.toSet().toList(),
      startedAt: now,
      deadline: timed ? now.add(const Duration(minutes: 45)) : null,
    );
    await _commit(
      PracticeProgress(
        scope: value.scope,
        sessions: [...value.sessions, session],
        saved: value.saved,
        lastSynced: value.lastSynced,
      ),
    );
  }

  Future<void> update(PracticeSession session) => _commit(
    PracticeProgress(
      scope: value.scope,
      sessions: [
        for (final s in value.sessions)
          if (s.id == session.id) session else s,
      ],
      saved: value.saved,
      lastSynced: value.lastSynced,
    ),
  );
  Future<void> select(int sessionId, int questionId, List<int> selected) async {
    final s = value.sessions.firstWhere((s) => s.id == sessionId);
    if (s.complete || s.checked.contains(questionId)) return;
    await update(
      s.copy(answers: {...s.answers, questionId: List<int>.from(selected)}),
    );
  }

  Future<void> check(int sessionId, int questionId) async {
    final s = value.sessions.firstWhere((s) => s.id == sessionId);
    await update(
      s.copy(
        checked: {...s.checked, questionId},
        reviewedAt: {...s.reviewedAt, questionId: DateTime.now().toUtc()},
      ),
    );
  }

  Future<void> move(int sessionId, int index) async {
    final s = value.sessions.firstWhere((s) => s.id == sessionId);
    await update(s.copy(index: index.clamp(0, s.questionIds.length - 1)));
  }

  Future<void> finish(int sessionId) async {
    final s = value.sessions.firstWhere((s) => s.id == sessionId);
    if (!s.complete) {
      final now = DateTime.now().toUtc();
      await update(
        s.copy(
          endedAt: now,
          reviewedAt: {
            ...s.reviewedAt,
            for (final id in s.answers.keys)
              if (!s.reviewedAt.containsKey(id)) id: now,
          },
        ),
      );
    }
  }

  Future<void> bookmark(int questionId) async {
    final saved = {...value.saved};
    if (!saved.add(questionId)) saved.remove(questionId);
    await _commit(
      PracticeProgress(
        scope: value.scope,
        sessions: value.sessions,
        saved: saved,
        lastSynced: value.lastSynced,
      ),
    );
  }

  Future<void> recordSync() => _commit(
    PracticeProgress(
      scope: value.scope,
      sessions: value.sessions,
      saved: value.saved,
      lastSynced: DateTime.now().toUtc(),
    ),
  );

  Future<void> mergeRemote(
    Map<String, dynamic> remote,
    QuestionBank bank,
  ) async {
    final merged = {for (final s in value.sessions) s.id: s};
    for (final raw in remote['attempts'] as List? ?? []) {
      final j = Map<String, dynamic>.from(raw as Map);
      final examId = (j['exam_id'] as num).toInt();
      final exam = bank.exams.where((e) => e.id == examId).firstOrNull;
      // Only restore UK attempts that reference bundled questions.
      if (exam == null) continue;
      final id = (j['id'] as num).toInt();
      if (merged.containsKey(id)) continue; // Local in-progress work wins.
      final selected = <int, List<int>>{};
      for (final a in (remote['answers'] as List? ?? [])) {
        if (a['attempt_id'] != id) continue;
        final q = bank.byId[(a['question_id'] as num).toInt()];
        if (q == null) continue;
        final values = a['selected'] is String
            ? _decodeSelections(a['selected'] as String)
            : List<int>.from(a['selected'] as List? ?? []);
        selected[q.id] = [
          for (final c in values)
            if (q.optionIds.contains(c)) q.optionIds.indexOf(c),
        ];
      }
      final ended = j['ended_at'] == null
          ? null
          : DateTime.tryParse(j['ended_at'].toString());
      merged[id] = PracticeSession(
        id: id,
        examId: examId,
        title: exam.title,
        mode: j['mode'] as String? ?? 'practice',
        questionIds: exam.questionIds,
        startedAt: DateTime.parse(j['started_at'].toString()),
        endedAt: ended,
        deadline: ended == null && j['mode'] == 'mock'
            ? DateTime.parse(
                j['started_at'].toString(),
              ).add(const Duration(minutes: 45))
            : null,
        archivedPercent: ended == null
            ? null
            : (j['score_percent'] as num?)?.toInt(),
        archivedCorrect: ended == null ? null : (j['score'] as num?)?.toInt(),
        answers: selected,
        checked: selected.keys.toSet(),
        index: selected.length.clamp(0, exam.questionIds.length - 1),
      );
    }
    final saved = {...value.saved};
    for (final raw in remote['saved'] as List? ?? []) {
      final id = (raw['question_id'] as num).toInt();
      if (bank.byId.containsKey(id)) saved.add(id);
    }
    final sessions = merged.values.toList()
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    await _commit(
      PracticeProgress(
        scope: value.scope,
        sessions: sessions,
        saved: saved,
        lastSynced: value.lastSynced,
      ),
    );
  }
}

List<int> _decodeSelections(String raw) {
  // Backend stores JSON arrays of choice IDs.
  return List<int>.from((jsonDecode(raw) as List));
}

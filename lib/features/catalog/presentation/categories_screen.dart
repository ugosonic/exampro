import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:exampro/common/widgets/upgrade_button.dart';
import 'package:exampro/core/offline/library_index.dart';
import 'package:exampro/core/offline/question_bank.dart';
import 'package:exampro/core/offline/practice_progress.dart';
import 'package:exampro/core/purchases/content_access.dart';

class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});
  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  String _query = '';
  bool _tests = false, _busy = false;
  Future<void> _startTopic(LibraryTopic topic, List<int> ids) async {
    if (_busy || ids.isEmpty) return;
    setState(() => _busy = true);
    try {
      final progress = ref.read(practiceProgressProvider.notifier);
      await progress.ready;
      await progress.start(examId: 0, title: topic.title, questionIds: ids);
      if (mounted) {
        final id = ref.read(practiceProgressProvider).requireValue.active!.id;
        context.push('/player/$id');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open this practice. Please retry.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openTopic(LibraryTopic topic, ContentAccess access) async {
    final ids = topic.questionIds.where(access.canQuestion).toList();
    if (ids.isEmpty) {
      context.push('/unlock');
      return;
    }
    if (access.full || ids.length == topic.questionIds.length) {
      await _startTopic(topic, ids);
      return;
    }
    final count = ids.length, total = topic.questionIds.length;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(topic.title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text('$count free · $total total questions'),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () {
                  Navigator.pop(sheet);
                  _startTopic(topic, ids);
                },
                child: const Text('Practise free questions'),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: upgradeGold,
                  foregroundColor: const Color(0xFF0B1630),
                ),
                onPressed: () {
                  Navigator.pop(sheet);
                  context.push('/unlock');
                },
                icon: const Icon(Icons.bolt_rounded),
                label: const Text('Upgrade'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bank = ref.watch(questionBankProvider);
    final access = ref.watch(contentAccessProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('UK library'),
        actions: [
          IconButton(
            tooltip: 'Home',
            icon: const Icon(Icons.home_outlined),
            onPressed: () => context.go('/dashboard'),
          ),
        ],
      ),
      body: bank.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(questionBankProvider),
            child: const Text('Retry library'),
          ),
        ),
        data: (b) {
          if (access == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final topics = indexLibrary(b, query: _query);
          final chapters = {...handbookChapters};
          if (topics.any((t) => t.chapter == 0)) {
            chapters[0] = 'Additional practice';
          }
          final tests = [...access.orderedExams]
            ..sort(
              (a, b) => naturalTitle(a.title).compareTo(naturalTitle(b.title)),
            );
          final testGroups = <String, List<UkExam>>{};
          for (final exam in tests.where(
            (e) => ('${e.title} ${e.topic}').toLowerCase().contains(
              _query.trim().toLowerCase(),
            ),
          )) {
            final group = freeUkExamIds.contains(exam.id)
                ? 'Free tests'
                : exam.title.toLowerCase().contains('mock')
                ? 'Mock exams'
                : exam.topic == 'Mixed questions'
                ? 'Mixed practice'
                : exam.topic;
            testGroups.putIfAbsent(group, () => []).add(exam);
          }
          final sortedGroups = testGroups.keys.toList()
            ..sort((a, b) {
              const first = ['Free tests', 'Mixed practice', 'Mock exams'];
              final ai = first.indexOf(a), bi = first.indexOf(b);
              if (ai >= 0 || bi >= 0) {
                return (ai < 0 ? 99 : ai).compareTo(bi < 0 ? 99 : bi);
              }
              return a.compareTo(b);
            });
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              TextField(
                key: const Key('library_search'),
                decoration: const InputDecoration(
                  hintText: 'Search topics or tests',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: 14),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: false,
                    label: Text('Chapters'),
                    icon: Icon(Icons.menu_book_outlined),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text('Tests'),
                    icon: Icon(Icons.quiz_outlined),
                  ),
                ],
                selected: {_tests},
                onSelectionChanged: (value) =>
                    setState(() => _tests = value.first),
              ),
              const SizedBox(height: 16),
              if (!_tests) ...[
                if (topics.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No matching topics'),
                  ),
                for (final chapter in chapters.entries)
                  if (topics.any((t) => t.chapter == chapter.key))
                    Card(
                      child: ExpansionTile(
                        key: ValueKey('chapter_${chapter.key}_$_query'),
                        initiallyExpanded: _query.isNotEmpty,
                        leading: CircleAvatar(
                          child: chapter.key == 0
                              ? const Icon(Icons.more_horiz)
                              : Text(chapter.key.toString()),
                        ),
                        title: Text(chapter.value),
                        subtitle: Text(
                          '${topics.where((t) => t.chapter == chapter.key).fold<int>(0, (sum, t) => sum + t.questionIds.length)} questions',
                        ),
                        children: [
                          for (final topic in topics.where(
                            (t) => t.chapter == chapter.key,
                          ))
                            ListTile(
                              title: Text(topic.title),
                              subtitle: Text(
                                '${topic.questionIds.length} questions${access.full ? '' : ' · ${topic.questionIds.where(access.canQuestion).length} free'}',
                              ),
                              trailing: Icon(
                                topic.questionIds.any(access.canQuestion)
                                    ? Icons.chevron_right
                                    : Icons.lock_outline,
                              ),
                              onTap: _busy
                                  ? null
                                  : () => _openTopic(topic, access),
                            ),
                        ],
                      ),
                    ),
              ] else ...[
                if (testGroups.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No matching tests'),
                  ),
                for (final group in sortedGroups)
                  Card(
                    child: ExpansionTile(
                      key: ValueKey('tests_${group}_$_query'),
                      initiallyExpanded:
                          group == 'Free tests' || _query.isNotEmpty,
                      title: Text(group),
                      subtitle: Text('${testGroups[group]!.length} tests'),
                      children: [
                        for (final e in testGroups[group]!)
                          ListTile(
                            title: Text(e.title),
                            subtitle: Text('${e.questionIds.length} questions'),
                            trailing: Icon(
                              access.canExam(e.id)
                                  ? Icons.chevron_right
                                  : Icons.lock_outline,
                            ),
                            onTap: () => context.push(
                              access.canExam(e.id)
                                  ? '/exam/${e.id}'
                                  : '/unlock',
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
              if (!access.full)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: UpgradeButton(),
                ),
            ],
          );
        },
      ),
    );
  }
}

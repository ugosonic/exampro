import 'package:exampro/core/purchases/purchase_controller.dart';
import 'package:exampro/features/test_date/test_countdown_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:exampro/common/widgets/uk_brand.dart';
import 'package:exampro/core/offline/practice_progress.dart';
import 'package:exampro/core/sync/sync_service.dart';
import 'package:exampro/core/auth/token_store.dart';
import 'package:exampro/core/storage/secure_storage.dart';
import 'package:exampro/features/auth/application/auth_session.dart';
import 'package:exampro/app/theme/theme_controller.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _syncing = false;
  String? _message;
  Future<void> _sync() async {
    setState(() {
      _syncing = true;
      _message = null;
    });
    try {
      await ref.read(syncServiceProvider).syncAll();
      if (mounted) {
        setState(() => _message = 'Your results are up to date online.');
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'Could not update online. Your progress is safe on this device. Check your connection or sign in again.',
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(practiceProgressProvider).valueOrNull;
    final user = ref.watch(currentUserProvider);
    final theme = Theme.of(context);
    final mode = ref.watch(themeModeProvider);
    final full = ref.watch(fullAccessProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your profile'),
        actions: [
          IconButton(
            tooltip: 'Home',
            onPressed: () => context.go('/dashboard'),
            icon: const Icon(Icons.home_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const UkLogo(size: 76),
          const SizedBox(height: 20),
          Text(
            user == null ? 'Your offline profile' : 'Welcome back',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            user?.email ?? 'No account needed to learn and practise.',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 24),
          Card(
            child: ListTile(
              leading: Icon(
                full ? Icons.lock_open : Icons.workspace_premium_outlined,
              ),
              title: Text(
                full ? 'All tests unlocked' : 'Upgrade for full access',
              ),
              subtitle: Text(
                full
                    ? 'Your one-time unlock is saved for offline use.'
                    : 'One purchase unlocks every other test and practice set.',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/unlock'),
            ),
          ),
          const SizedBox(height: 18),
          const TestCountdownCard(),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const OfflinePill(),
                  const SizedBox(height: 18),
                  Text(
                    'Your progress stays with you.',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Answers, bookmarks, results and your place in a test save automatically on this device.',
                    style: TextStyle(height: 1.6),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '${p?.sessions.where((s) => s.complete).length ?? 0} completed tests · ${p?.saved.length ?? 0} saved questions',
                  ),
                  const SizedBox(height: 8),
                  if (p?.active != null)
                    Text('Ready to resume: ${p!.active!.title}'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.cloud_sync_outlined, size: 34),
                  const SizedBox(height: 14),
                  Text(
                    'Update your progress online',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Sign in and tap Update online to back up completed UK test results and saved questions, and bring back results from your account. Active tests and study-all sessions stay saved on this device.',
                    style: TextStyle(height: 1.6),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    p?.lastSynced == null
                        ? 'Not updated online yet'
                        : 'Last updated: ${p!.lastSynced!.toLocal().toString().substring(0, 16)}',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (_message != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(
                        _message!,
                        style: const TextStyle(height: 1.5),
                      ),
                    ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _syncing
                        ? null
                        : user == null
                        ? () => context.push('/auth')
                        : _sync,
                    icon: Icon(
                      user == null ? Icons.login : Icons.cloud_upload_outlined,
                    ),
                    label: Text(
                      _syncing
                          ? 'Updating…'
                          : user == null
                          ? 'Sign in for online backup'
                          : 'Update online',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Appearance',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<ThemeMode>(
                    initialValue: mode,
                    items: const [
                      DropdownMenuItem(
                        value: ThemeMode.system,
                        child: Text('Use device theme'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.light,
                        child: Text('Light'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.dark,
                        child: Text('Dark'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        ref.read(themeModeProvider.notifier).state = value;
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          if (user != null) ...[
            const SizedBox(height: 18),
            OutlinedButton(
              onPressed: _syncing
                  ? null
                  : () async {
                      await ref
                          .read(practiceProgressProvider.notifier)
                          .activateAccount(null);
                      await ref.read(tokenStoreProvider).clear();
                      await SecureStore().delete('uk_cached_user');
                      ref.read(currentUserProvider.notifier).state = null;
                      if (context.mounted) context.go('/auth');
                    },
              child: const Text('Sign out'),
            ),
          ],
          const SizedBox(height: 30),
          const Text(
            'Life in the UK',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const SelectableText(
            'Zenovtech\ninfo@zenovtech.com',
            textAlign: TextAlign.center,
            style: TextStyle(height: 1.7),
          ),
          const SizedBox(height: 14),
          const Text(
            'Independent practice app. Not affiliated with the Home Office.\nVersion 1.3.1',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, height: 1.6),
          ),
        ],
      ),
    );
  }
}

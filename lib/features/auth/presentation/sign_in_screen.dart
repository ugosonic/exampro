import 'package:exampro/features/auth/presentation/sign_in_state.dart';
import 'package:exampro/features/auth/data/auth_repository.dart';
import 'package:exampro/features/auth/application/auth_session.dart';
import 'package:exampro/core/config/env_loader.dart';
import 'package:exampro/core/offline/practice_progress.dart';
import 'package:exampro/common/widgets/uk_brand.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});
  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  bool _obscure = true, _register = false, _resetting = false;
  Future<void> _submit() async {
    final ok = await ref
        .read(signInControllerProvider.notifier)
        .submit(register: _register);
    if (!mounted || !ok) return;
    try {
      await ref
          .read(practiceProgressProvider.notifier)
          .activateAccount(ref.read(currentUserProvider)?.email);
      if (mounted) context.go('/dashboard');
    } catch (_) {
      if (mounted) {
        _message(
          'Signed in, but the local save could not be opened. Please try again.',
        );
      }
    }
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  Future<void> _reset() async {
    final email = ref.read(signInControllerProvider).email.trim();
    if (!email.contains('@')) {
      _message('Enter your email address first.');
      return;
    }
    setState(() => _resetting = true);
    try {
      await ref.read(authRepositoryProvider).requestPasswordReset(email);
      if (mounted) {
        _message(
          'If an account exists, password reset instructions have been requested.',
        );
      }
    } catch (_) {
      if (mounted) {
        _message('Could not request a reset. Check your internet connection.');
      }
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final env = ref.watch(envLoaderProvider);
    if (!env.hasValue) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final state = ref.watch(signInControllerProvider);
    final controller = ref.read(signInControllerProvider.notifier);
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(26, 30, 26, 24),
              children: [
                Row(
                  children: [
                    const UkLogo(size: 54),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'LIFE IN THE UK',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                            ),
                          ),
                          Text(
                            'UK citizenship practice',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const OfflinePill(),
                  ],
                ),
                const SizedBox(height: 42),
                Text(
                  _register
                      ? 'Your UK journey starts here.'
                      : 'A little practice.\nA brighter future.',
                  style: theme.textTheme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Sign in to update your progress online. Every question is ready to practise offline.',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 28),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _register ? 'Create your account' : 'Welcome back',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 22),
                          TextField(
                            key: const Key('email_field'),
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.email],
                            autocorrect: false,
                            enabled: !state.loading,
                            decoration: InputDecoration(
                              labelText: 'Email address',
                              hintText: 'you@example.com',
                              prefixIcon: const Icon(Icons.mail_outline),
                              errorText: state.emailError,
                            ),
                            onChanged: controller.onEmailChanged,
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            key: const Key('password_field'),
                            obscureText: _obscure,
                            enableSuggestions: false,
                            autocorrect: false,
                            autofillHints: [
                              _register
                                  ? AutofillHints.newPassword
                                  : AutofillHints.password,
                            ],
                            enabled: !state.loading,
                            onSubmitted: (_) {
                              if (state.canSubmit && !state.loading) _submit();
                            },
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline),
                              errorText: state.passwordError,
                              suffixIcon: IconButton(
                                key: const Key('password_visibility'),
                                tooltip: _obscure
                                    ? 'Show password'
                                    : 'Hide password',
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            onChanged: controller.onPasswordChanged,
                          ),
                          if (!_register)
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: state.loading || _resetting
                                    ? null
                                    : _reset,
                                child: Text(
                                  _resetting
                                      ? 'Requesting…'
                                      : 'Forgot password?',
                                ),
                              ),
                            ),
                          if (state.errorMessage != null)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Text(
                                state.errorMessage!,
                                style: TextStyle(
                                  color: theme.colorScheme.error,
                                ),
                              ),
                            ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: state.canSubmit && !state.loading
                                ? _submit
                                : null,
                            child: state.loading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(
                                    _register ? 'Create account' : 'Sign in',
                                  ),
                          ),
                          TextButton(
                            onPressed: state.loading
                                ? null
                                : () => setState(() => _register = !_register),
                            child: Text(
                              _register
                                  ? 'Already have an account? Sign in'
                                  : 'New here? Create an account',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                OutlinedButton.icon(
                  key: const Key('offline_continue'),
                  onPressed: state.loading
                      ? null
                      : () async {
                          await ref
                              .read(practiceProgressProvider.notifier)
                              .ready;
                          if (context.mounted &&
                              ref.read(practiceProgressProvider).hasValue) {
                            context.go('/dashboard');
                          }
                        },
                  icon: const Icon(Icons.wifi_off_rounded),
                  label: const Text('Continue offline'),
                ),
                const SizedBox(height: 22),
                const Text(
                  'By Zenovtech  ·  info@zenovtech.com',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 8),
                Text(
                  'Independent practice app. Not affiliated with the Home Office.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

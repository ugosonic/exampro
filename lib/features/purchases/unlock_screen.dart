import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:exampro/common/widgets/upgrade_button.dart';
import 'package:exampro/core/purchases/purchase_controller.dart';

class UnlockScreen extends ConsumerWidget {
  const UnlockScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final purchase = ref.watch(purchasesProvider);
    final controller = ref.read(purchasesProvider.notifier);
    final price = purchase.price;
    final message = purchase.message;
    return Scaffold(
      appBar: AppBar(title: const Text('Upgrade')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 12),
            const Icon(Icons.lock_open_rounded, size: 48, color: upgradeGold),
            const SizedBox(height: 20),
            Text(
              purchase.unlocked ? 'All tests unlocked' : 'Unlock every test',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            const Text(
              'All chapters, practice and mocks.\nOne payment. No subscription.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            if (purchase.unlocked)
              FilledButton(
                onPressed: () => context.go('/categories'),
                child: const Text('Explore all tests'),
              )
            else
              FilledButton.icon(
                key: const Key('buy_unlock'),
                style: FilledButton.styleFrom(
                  backgroundColor: upgradeGold,
                  foregroundColor: const Color(0xFF0B1630),
                ),
                onPressed: purchase.canBuy ? controller.buy : null,
                icon: const Icon(Icons.bolt_rounded),
                label: Text(
                  purchase.loading
                      ? 'Loading…'
                      : purchase.buying
                      ? 'Confirming…'
                      : price == null
                      ? 'Store unavailable'
                      : 'Unlock all — $price',
                ),
              ),
            if (message != null && !purchase.unlocked)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  message.startsWith('Purchases are not available')
                      ? 'Purchases are not available yet.'
                      : message,
                  key: const Key('purchase_message'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            if (!purchase.unlocked && !purchase.canBuy)
              TextButton(
                onPressed: purchase.buying ? null : controller.refresh,
                child: const Text('Retry'),
              ),
            TextButton(
              key: const Key('restore_purchases'),
              onPressed: purchase.buying || purchase.restoring
                  ? null
                  : controller.restore,
              child: Text(
                purchase.restoring ? 'Restoring?' : 'Restore purchases',
              ),
            ),
            TextButton(
              key: const Key('continue_free_tests'),
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/categories'),
              child: const Text('Not now'),
            ),
          ],
        ),
      ),
    );
  }
}

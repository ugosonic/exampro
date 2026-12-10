import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

const upgradeGold = Color(0xFFFFC857);

class UpgradeButton extends StatelessWidget {
  const UpgradeButton({super.key});
  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(
      backgroundColor: upgradeGold,
      foregroundColor: const Color(0xFF0B1630),
    ),
    onPressed: () => context.push('/unlock'),
    icon: const Icon(Icons.bolt_rounded, size: 20),
    label: const Text('Upgrade'),
  );
}

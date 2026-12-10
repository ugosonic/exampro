import 'package:flutter/material.dart';

const ukNavy = Color(0xFF0B1836),
    ukBlue = Color(0xFF315CED),
    ukRed = Color(0xFFE84258);
const ukAppName = 'Life in the UK';

class UkLogo extends StatelessWidget {
  final double size;
  const UkLogo({super.key, this.size = 80});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * .23),
    child: Image.asset(
      'assets/branding/uk_logo.png',
      width: size,
      height: size,
      fit: BoxFit.cover,
      cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
      semanticLabel: 'Life in the UK, Union Jack shield',
    ),
  );
}

class OfflinePill extends StatelessWidget {
  const OfflinePill({super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(30),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.offline_pin_outlined, size: 16),
        SizedBox(width: 6),
        Text(
          'Ready offline',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

class SaveError extends StatelessWidget {
  final Object error;
  final VoidCallback retry;
  const SaveError({super.key, required this.error, required this.retry});
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.folder_off_outlined, size: 40),
          const SizedBox(height: 16),
          const Text(
            'Your saved progress could not be opened. Your existing save has been kept.',
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: retry, child: const Text('Try again')),
        ],
      ),
    ),
  );
}

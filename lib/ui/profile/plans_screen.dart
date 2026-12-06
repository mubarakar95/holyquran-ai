import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';
import '../recite/recite_panel.dart';

/// A placeholder price: nothing is on sale.
const plusPrice = 'AED 14.99';

const _standard = [
  'Mushaf with page frames and page turning',
  'Recitation check on your phone: wrong, missed and extra words, skipped passages',
  'Hide the text while you recite from memory',
  'Listening, word meanings and translation',
  'Daily goal and streak',
];

/// None of these exist yet.
const _plus = [
  'Higher-accuracy checking with larger models',
  'Tajweed and pronunciation feedback',
  'Mistake history across sessions',
  'Memorisation plans and revision reminders',
];

/// A demonstration of how plans could look. It takes no payment and unlocks nothing.
class PlansScreen extends ConsumerWidget {
  const PlansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));

    Widget feature(String text, {required bool ready}) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                ready ? Icons.check_circle_rounded : Icons.schedule_rounded,
                size: 18,
                color: ready ? colors.accent : colors.muted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(text, style: TextStyle(fontSize: 14, height: 1.35, color: colors.foreground)),
              ),
            ],
          ),
        );

    Widget heading(String name, String price, String note) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name.toUpperCase(), style: AppText.eyebrow(colors.muted)),
            const SizedBox(height: 8),
            Text(price, style: AppText.display(colors.foreground, size: 32)),
            const SizedBox(height: 4),
            Text(note, style: TextStyle(fontSize: 13, color: colors.muted)),
          ],
        );

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        scrolledUnderElevation: 0,
        title: const Text('Plans'),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.paddingOf(context).bottom + 32),
        children: [
          Text(
            'Preview only. Plus is not on sale, and nothing here is charged.',
            style: TextStyle(fontSize: 14, color: colors.muted),
          ),
          const SizedBox(height: 18),
          AppCard(
            colors: colors,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                heading('Standard', 'Free', 'Everything the app does today'),
                const SizedBox(height: 6),
                for (final text in _standard) feature(text, ready: true),
                const SizedBox(height: 18),
                OutlinedButton(onPressed: null, child: const Text('Your plan')),
              ],
            ),
          ),
          const SizedBox(height: 16),
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: colors.accent, width: 1.5),
            ),
            child: AppCard(
              colors: colors,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  heading('Plus', plusPrice, 'per month · planned'),
                  const SizedBox(height: 6),
                  for (final text in _plus) feature(text, ready: false),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (dialog) => AlertDialog(
                        title: const Text('Not available yet'),
                        content: const Text('Plus is a preview of what may come. Nothing has been charged.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.of(dialog).pop(), child: const Text('OK')),
                        ],
                      ),
                    ),
                    child: const Text('Choose Plus'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(reciteLimits, style: TextStyle(fontSize: 12, height: 1.4, color: colors.muted)),
          const SizedBox(height: 10),
          Text(
            'Recitation check: Tilawa model (CC BY 4.0). Quran reference text: Tanzil.net.',
            style: TextStyle(fontSize: 12, height: 1.4, color: colors.muted),
          ),
        ],
      ),
    );
  }
}

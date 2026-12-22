import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/access/free_access.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/access_provider.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';
import '../recite/recite_panel.dart';

/// A placeholder price: nothing is on sale.
const plusPrice = 'AED 14.99';

const _standard = [
  'Mushaf with page frames and page turning',
  'Recitation check on your phone: wrong, missed and extra words, skipped passages',
  'Tajweed hints on your phone: madd lengths, ghunna, qalqala and letter sounds',
  'Hide the text while you recite from memory',
  'A hifz plan for any surah, any juz or the whole Quran, with daily reviews',
  'Listening, word meanings and translations in 25 languages',
  'Daily training and streak',
];

/// None of these exist yet.
const _plus = [
  'Higher-accuracy checking with larger models',
  'Mistake history across sessions',
  'Revision reminders',
];

/// A demonstration of how plans could look. It takes no payment and unlocks nothing.
class PlansScreen extends ConsumerWidget {
  const PlansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));

    Widget feature(String text, {required bool ready}) => Padding(
          padding: const EdgeInsets.only(top: 9),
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
            Text(name, style: AppText.eyebrow(colors.muted).copyWith(fontSize: 13)),
            const SizedBox(height: 4),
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
        title: const Text('Membership'),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(AppSpace.gutter, 4, AppSpace.gutter, MediaQuery.paddingOf(context).bottom + 32),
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
          const SizedBox(height: AppSpace.gap),
          DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: colors.accent, width: 1.5),
            ),
            child: AppCard(
              colors: colors,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  heading('Plus', plusPrice, 'a month, planned'),
                  const SizedBox(height: 6),
                  for (final text in _plus) feature(text, ready: false),
                  const SizedBox(height: 18),
                  // The licence of the tajweed model wants the free route shown
                  // before any payment is asked for, so it sits above the button.
                  _FreeRoute(colors: colors),
                  const SizedBox(height: 14),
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
            'Recitation check: Tilawa model (CC BY 4.0). Tajweed hints: Quran Muaalem model (QML 1.0). '
            'Quran reference text: Tanzil.net.',
            style: TextStyle(fontSize: 12, height: 1.4, color: colors.muted),
          ),
        ],
      ),
    );
  }
}

/// Plus at no cost: automatic in Low and Lower-middle income economies, and
/// for anyone who says they can't afford it.
class _FreeRoute extends ConsumerWidget {
  final AppColors colors;
  const _FreeRoute({required this.colors});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reason = ref.watch(freeAccessProvider);
    final text = switch (reason) {
      FreeAccessReason.region => 'Plus is free in your country. Nothing to ask for.',
      FreeAccessReason.declared => 'Plus is free for you. Thank you for telling us.',
      FreeAccessReason.none =>
        'Can\'t afford Plus? Use it free. There is nothing to prove, and it is free automatically '
            'in low and lower-middle income countries.',
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.tile),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.volunteer_activism_rounded, size: 20, color: colors.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(text, style: TextStyle(fontSize: 14, height: 1.35, color: colors.foreground)),
              ),
            ],
          ),
          if (reason == FreeAccessReason.none) ...[
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => ref.read(freeAccessProvider.notifier).declare(),
              child: const Text('I can\'t afford it, use Plus free'),
            ),
          ],
        ],
      ),
    );
  }
}

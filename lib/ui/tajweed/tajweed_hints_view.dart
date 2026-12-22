import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/qcf4_models.dart';
import '../../core/models/recitation.dart';
import '../../core/tajweed/tajweed_hints.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/service_providers.dart';
import '../../providers/recite_provider.dart';
import '../../providers/tajweed_provider.dart';
import 'tajweed_screen.dart';
import '../common/qalam.dart';
import '../common/motion.dart';

/// An ayah's words, to show which one a hint is about.
final _ayahWordsProvider = FutureProvider.family<List<String>, String>((ref, key) async {
  final parts = key.split(':').map(int.parse).toList();
  final text = await ref.watch(quranDataServiceProvider).getAyahArabicText(parts[0], parts[1]);
  return text?.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList() ?? const [];
});

/// What the tajweed model found in the latest take, or where it stands.
/// Offers the model when it isn't downloaded yet.
class TajweedHintsView extends ConsumerWidget {
  final AppColors colors;

  /// Show at most this many; the rest are counted.
  final int limit;
  const TajweedHintsView({super.key, required this.colors, this.limit = 6});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final take = ref.watch(reciteProvider);
    final tajweed = ref.watch(tajweedProvider);
    final hints = ref.watch(takeHintsProvider);
    final muted = TextStyle(fontSize: 13, height: 1.4, color: colors.muted);

    void open() => Navigator.of(context).push(OpenRoute(builder: (_) => const TajweedScreen()));

    Widget box(List<Widget> children) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.border),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        );

    Widget heading(String title, [String? note]) => Row(
          children: [
            Icon(Qalam.wave, size: 18, color: colors.accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: colors.foreground)),
            ),
            if (note != null) Text(note, style: muted),
          ],
        );

    if (take.tajweed == TajweedStatus.off) {
      if (tajweed.active || !ReciteController.supported) return const SizedBox.shrink();
      return box([
        heading('Tajweed hints'),
        const SizedBox(height: 6),
        Text('Get hints on madd, ghunna, qalqala and vowels as you recite.', style: muted),
        Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: open, child: const Text('Set up'))),
      ]);
    }
    if (take.tajweed == TajweedStatus.listening || take.tajweed == TajweedStatus.checking) {
      return box([
        heading('Tajweed hints'),
        const SizedBox(height: 8),
        Row(children: [
          const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: 10),
          Text(take.tajweed == TajweedStatus.checking ? 'Checking tajweed…' : 'Listening for tajweed', style: muted),
        ]),
      ]);
    }
    if (take.tajweed == TajweedStatus.failed) {
      return box([
        heading('Tajweed hints'),
        const SizedBox(height: 6),
        Text('The tajweed check did not run this time.', style: muted)
      ]);
    }
    if (hints == null) return const SizedBox.shrink();

    final shown = hints.take(limit).toList();
    return box([
      heading('Tajweed hints', hints.isEmpty ? null : '${hints.length}'),
      const SizedBox(height: 4),
      if (hints.isEmpty)
        Text('Nothing to point out in the words you recited.', style: muted)
      else
        for (final hint in shown) _HintRow(colors: colors, hint: hint),
      if (hints.length > shown.length)
        Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('and ${hints.length - shown.length} more', style: muted)),
      const SizedBox(height: 8),
      Text('From an AI model that can be wrong. Check with your teacher.', style: muted),
    ]);
  }
}

class _HintRow extends ConsumerWidget {
  final AppColors colors;
  final TajweedHint hint;
  const _HintRow({required this.colors, required this.hint});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final words = ref.watch(_ayahWordsProvider(hint.ayah)).valueOrNull;
    final word = words != null && hint.word < words.length ? words[hint.word] : null;
    final surah = SURAH_NAMES[hint.surahNumber]?.englishName ?? 'Surah ${hint.surahNumber}';
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(hint.title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: colors.foreground)),
                const SizedBox(height: 2),
                Text('${hint.detail} · $surah ${hint.ayahNumber}',
                    style: TextStyle(fontSize: 13, height: 1.35, color: colors.muted)),
              ],
            ),
          ),
          if (word != null) ...[
            const SizedBox(width: 12),
            Text(word,
                textDirection: TextDirection.rtl,
                style: TextStyle(fontFamily: 'Amiri', fontSize: 22, height: 1.4, color: colors.accent)),
          ],
        ],
      ),
    );
  }
}

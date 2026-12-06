import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/qcf4_models.dart';
import '../../core/models/surah_pages.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_tab_provider.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/reading_progress_provider.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';
import '../learn/learn_screen.dart';
import '../mushaf/mushaf_page_view.dart';
import '../mushtabihat/mushtabihat_screen.dart';
import 'goal_sheet.dart';

/// Home: where you left off, today's goal and the ways to study.
class PracticeScreen extends ConsumerWidget {
  const PracticeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
    final page = ref.watch(quranPageProvider.select((s) => s.currentPage));
    final progress = ref.watch(readingProgressProvider);
    final now = DateTime.now();
    final today = progress.pagesOn(now);
    final streak = progress.streak(now);
    final surah = SURAH_NAMES[surahForPage(page)]!;
    void openMushaf() => ref.read(appTabProvider.notifier).state = AppTab.mushaf;
    void push(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

    return WashScreen(
      colors: colors,
      title: 'Salaam',
      subtitle: today == 0
          ? 'Open the mushaf to begin today.'
          : "You've read $today ${today == 1 ? 'page' : 'pages'} today.",
      children: [
        AppCard(
          colors: colors,
          padding: EdgeInsets.zero,
          onTap: openMushaf,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 170,
                child: ColoredBox(
                  color: colors.background,
                  child: MushafPagePreview(pageNumber: page),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(surah.englishName,
                              style: AppText.title(colors.foreground, size: 23)),
                        ),
                        Text(surah.name,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(fontFamily: 'Amiri', fontSize: 23, color: colors.foreground)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text('JUZ ${juzForPage(page)}  ·  PAGE $page', style: AppText.eyebrow(colors.muted)),
                    const SizedBox(height: 18),
                    FilledButton(onPressed: openMushaf, child: const Text('Continue')),
                  ],
                ),
              ),
            ],
          ),
        ),
        SectionTitle(
          colors: colors,
          title: 'Goal',
          action: 'Change',
          onAction: () => showGoalSheet(context),
        ),
        AppCard(
          colors: colors,
          onTap: openMushaf,
          child: Row(
            children: [
              SizedBox(
                width: 46,
                height: 46,
                child: CircularProgressIndicator(
                  value: (today / progress.dailyGoal).clamp(0.0, 1.0),
                  strokeWidth: 5,
                  strokeCap: StrokeCap.round,
                  backgroundColor: colors.border,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(goalTitle(progress.dailyGoal),
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: colors.foreground)),
                    const SizedBox(height: 3),
                    Text(
                      '${today < progress.dailyGoal ? '$today of ${progress.dailyGoal} today' : 'Done for today'}'
                      '${streak > 1 ? ' · $streak days in a row' : ''}',
                      style: TextStyle(fontSize: 13, color: colors.muted),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.muted),
            ],
          ),
        ),
        SectionTitle(colors: colors, title: 'Practice'),
        AppGroup(
          colors: colors,
          children: [
            AppRow(
              colors: colors,
              icon: Icons.school_rounded,
              title: 'Vocabulary',
              subtitle: 'Flashcards and quiz',
              onTap: () => push(const LearnVocabularyScreen()),
            ),
            AppRow(
              colors: colors,
              icon: Icons.compare_arrows_rounded,
              title: 'Mushtabihat',
              subtitle: 'Study similar verses',
              onTap: () => push(const MushtabihatScreen()),
            ),
            AppRow(
              colors: colors,
              icon: Icons.swipe_rounded,
              title: 'Word by word',
              subtitle: 'Swipe through the words of this page',
              onTap: () {
                if (!ref.read(quranPageProvider).showSwipeWBW) {
                  ref.read(quranPageProvider.notifier).toggleSwipeWBW();
                }
                openMushaf();
              },
            ),
          ],
        ),
      ],
    );
  }
}

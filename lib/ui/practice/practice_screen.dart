import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/qcf4_models.dart';
import '../../core/models/surah_pages.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_tab_provider.dart';
import '../../providers/journey_provider.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/reading_progress_provider.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';
import '../journey/journey_screen.dart';
import '../journey/lesson_screen.dart';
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
        SectionTitle(colors: colors, title: 'Learn'),
        _JourneyCard(colors: colors),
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

/// Entry to the Juz Amma path: what is next, and how much is waiting.
class _JourneyCard extends ConsumerWidget {
  final AppColors colors;

  const _JourneyCard({required this.colors});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final journey = ref.watch(journeyProvider);
    final now = DateTime.now();
    final due = journey.dueAt(now).length;
    final next = journey.nextUp(now);
    final total = journey.allNodes.length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: AppCard(
        colors: colors,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const JourneyScreen()),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.route_rounded, color: colors.accent, size: 20),
                const SizedBox(width: 8),
                Text('JUZ AMMA PATH', style: AppText.eyebrow(colors.muted)),
                const Spacer(),
                Icon(Icons.chevron_right_rounded, color: colors.muted),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              next?.title ?? 'Every lesson done',
              style: AppText.display(colors.foreground, size: 26),
            ),
            const SizedBox(height: 6),
            Text(
              due > 0
                  ? '$due to go over again · ${journey.nodesStarted} of $total done'
                  : '${journey.nodesStarted} of $total lessons done',
              style: TextStyle(fontSize: 14, color: colors.muted),
            ),
            if (next != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                height: 44,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.pill,
                    foregroundColor: colors.onPill,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => LessonScreen(node: next)),
                  ),
                  child: Text(
                    due > 0 ? 'Review' : 'Start',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

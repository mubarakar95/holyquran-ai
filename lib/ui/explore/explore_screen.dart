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
import '../mushaf/mushaf_page_view.dart';
import '../practice/goal_sheet.dart';
import '../settings/language_screen.dart';
import 'surah_browser.dart';

/// Plain reading: carry on, today's pages, and every surah and juz.
class ExploreScreen extends ConsumerWidget {
  const ExploreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final colors = AppColors.fromMode(settings.theme);
    final padding = MediaQuery.paddingOf(context);
    // Where reading stopped, even if a drill has opened another page since.
    final place = ref.watch(readingPlaceProvider);
    final int page = place ?? ref.watch(quranPageProvider.select((s) => s.currentPage));
    final progress = ref.watch(readingProgressProvider);
    final today = progress.pagesOn(DateTime.now());
    void openMushaf([int? at]) {
      final target = at ?? place;
      if (target != null) ref.read(quranPageProvider.notifier).goToPage(target);
      ref.read(readingPlaceProvider.notifier).clear();
      ref.read(appTabProvider.notifier).state = AppTab.mushaf;
    }

    return SurahBrowser(
      padding: EdgeInsets.fromLTRB(AppSpace.gutter, padding.top + 14, AppSpace.gutter, padding.bottom + 20),
      header: [
        ScreenTitle(colors: colors, title: 'Read', subtitle: 'The mushaf, its meaning and its reciters'),
        const SizedBox(height: 14),
        _ContinueCard(colors: colors, page: page, onTap: openMushaf),
        const SizedBox(height: AppSpace.gap),
        BentoRow(
          children: [
            BentoTile(
              colors: colors,
              icon: Icons.menu_book_rounded,
              tint: AppTint.fresh,
              title: today >= progress.dailyGoal ? 'Read today' : 'Pages today',
              subtitle: '$today of ${progress.dailyGoal}',
              onTap: () => showGoalSheet(context),
            ),
            BentoTile(
              colors: colors,
              icon: Icons.headphones_rounded,
              tint: AppTint.recent,
              title: 'Listen',
              subtitle: 'From this page',
              onTap: () {
                ref.read(readerIntentProvider.notifier).state = (task: ReaderTask.listen, verseKey: null);
                openMushaf();
              },
            ),
            BentoTile(
              colors: colors,
              icon: Icons.language_rounded,
              tint: AppTint.older,
              title: 'Meaning',
              subtitle: settings.language.name,
              onTap: () => LanguageScreen.open(context),
            ),
          ],
        ),
        const SizedBox(height: 6),
      ],
      onOpenPage: (page) {
        FocusManager.instance.primaryFocus?.unfocus();
        openMushaf(page);
      },
    );
  }
}

class _ContinueCard extends StatelessWidget {
  final AppColors colors;
  final int page;
  final VoidCallback onTap;

  const _ContinueCard({required this.colors, required this.page, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final surah = SURAH_NAMES[surahForPage(page)]!;
    const space = 6.0;
    return AppCard(
      colors: colors,
      padding: const EdgeInsets.all(space),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.inside(AppRadius.card, space)),
            child: SizedBox(
              height: 118,
              child: ColoredBox(color: colors.background, child: MushafPagePreview(pageNumber: page)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 6, 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        surah.englishName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.title(colors.foreground, size: 19),
                      ),
                      Text('Juz ${juzForPage(page)}, page $page', style: TextStyle(fontSize: 13, color: colors.muted)),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.gap),
                FilledButton(onPressed: onTap, child: const Text('Continue')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

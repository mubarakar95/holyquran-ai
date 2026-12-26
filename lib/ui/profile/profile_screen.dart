import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/journey_provider.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/reading_progress_provider.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../common/gemini_key_dialog.dart';
import '../common/shortcut_legend_widget.dart';
import '../downloads/download_manager_screen.dart';
import '../mushaf/reader_settings_sheet.dart';
import '../practice/goal_sheet.dart';
import '../practice/plan_screen.dart';
import '../settings/language_screen.dart';
import '../settings/quran_dressing_screen.dart';
import '../tajweed/tajweed_screen.dart';
import 'plans_screen.dart';
import '../common/qalam.dart';
import '../common/motion.dart';

/// Progress and preferences. There is no account: everything stays on the device.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final colors = AppColors.fromMode(settings.theme);
    final progress = ref.watch(readingProgressProvider);
    final journey = ref.watch(journeyProvider);
    final streak = journey.streak(DateTime.now());

    const label = TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Aura.ink);
    Widget stat(Aura aura, String title, int value, String unit) => AuraCard(
          aura: aura,
          core: const AuraCore(width: 0.62, height: 0.26),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: label),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 26),
                // Four digits still fit a third of a small screen.
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: DotNumber('$value', color: Colors.white, height: 34),
                  ),
                ),
              ),
              Text(unit, maxLines: 1, overflow: TextOverflow.ellipsis, style: label.copyWith(fontSize: 13)),
            ],
          ),
        );

    return WashScreen(
      aura: Aura.spark,
      colors: colors,
      title: 'You',
      subtitle: 'Your progress stays on this device.',
      children: [
        BentoRow(
          children: [
            stat(Aura.clay, 'In a row', streak, streak == 1 ? 'day' : 'days'),
            stat(Aura.orchid, 'By heart', journey.ayahsHeld, journey.ayahsHeld == 1 ? 'ayah' : 'ayahs'),
            stat(Aura.sky, 'Read', progress.totalPagesRead, progress.totalPagesRead == 1 ? 'page' : 'pages'),
          ],
        ),
        AppGroup(
          colors: colors,
          children: [
            AppRow(
              colors: colors,
              icon: Qalam.flag,
              title: 'Hifz plan',
              subtitle: '${planName(journey.plan)}, ${journey.plan.newPerDay} new a day',
              onTap: () => Navigator.of(context).push(OpenRoute(builder: (_) => const PlanScreen())),
            ),
            const LanguageRow(),
            AppRow(
              colors: colors,
              icon: Qalam.medal,
              tint: AppTint.recent,
              title: 'Membership',
              subtitle: 'Standard, free',
              onTap: () => Navigator.of(context).push(OpenRoute(builder: (_) => const PlansScreen())),
            ),
            AppRow(
              colors: colors,
              icon: Qalam.wave,
              tint: AppTint.teal,
              title: 'Tajweed hints',
              subtitle: 'On-device AI, free',
              onTap: () => Navigator.of(context).push(OpenRoute(builder: (_) => const TajweedScreen())),
            ),
            AppRow(
              colors: colors,
              icon: Qalam.info,
              tint: AppTint.plum,
              title: 'AI notice',
              subtitle: 'In 23 languages',
              onTap: () => Navigator.of(context).push(OpenRoute(builder: (_) => const AiNoticeScreen())),
            ),
          ],
        ),
        SectionTitle(colors: colors, title: 'Theme'),
        PillSegments<AppThemeMode>(
          colors: colors,
          options: const {
            AppThemeMode.light: 'Light',
            AppThemeMode.creme: 'Creme',
            AppThemeMode.dark: 'Dark',
          },
          selected: settings.theme,
          onSelected: ref.read(settingsProvider.notifier).setTheme,
        ),
        SectionTitle(colors: colors, title: 'Preferences'),
        AppGroup(
          colors: colors,
          children: [
            AppRow(
              colors: colors,
              icon: Qalam.target,
              tint: AppTint.fresh,
              title: 'Reading goal',
              subtitle: goalTitle(progress.dailyGoal),
              onTap: () => showGoalSheet(context),
            ),
            AppRow(
              colors: colors,
              icon: Qalam.tune,
              tint: AppTint.older,
              title: 'Reading options',
              subtitle: 'Word by word, translation, text size',
              onTap: () => showReaderSettings(context),
            ),
            AppRow(
              colors: colors,
              icon: Qalam.ornament,
              tint: AppTint.plum,
              title: 'Mushaf style',
              subtitle: 'Page frame, surah header, ayah marker',
              onTap: () => Navigator.of(context).push(OpenRoute(
                builder: (_) => QuranDressingScreen(
                  previewPageNumber: ref.read(quranPageProvider).currentPage,
                ),
              )),
            ),
            if (!kIsWeb)
              AppRow(
              colors: colors,
              icon: Qalam.download,
              tint: AppTint.teal,
              title: 'Offline audio',
              subtitle: 'Surahs and reciters',
              onTap: () => Navigator.of(context).push(OpenRoute(builder: (_) => const DownloadManagerScreen())),
            ),
            AppRow(
              colors: colors,
              icon: Qalam.key,
              tint: AppTint.recent,
              title: 'Gemini API key',
              subtitle: settings.geminiApiKey.isEmpty ? 'Not set' : 'Saved on this device',
              onTap: () => GeminiKeyDialog.show(context, ref, audioSync: false),
            ),
            AppRow(
              colors: colors,
              icon: Qalam.keyboard,
              tint: AppTint.rose,
              title: 'Keyboard shortcuts',
              onTap: () => ShortcutLegendDialog.show(context, colors),
            ),
          ],
        ),
      ],
    );
  }
}

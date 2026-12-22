import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/journey_provider.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/reading_progress_provider.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';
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

/// Progress and preferences. There is no account: everything stays on the device.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final colors = AppColors.fromMode(settings.theme);
    final progress = ref.watch(readingProgressProvider);
    final journey = ref.watch(journeyProvider);
    final now = DateTime.now();

    Widget stat(String value, String label) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: AppText.title(colors.foreground, size: 25)),
              const SizedBox(height: 1),
              Text(label, style: AppText.eyebrow(colors.muted)),
            ],
          ),
        );

    return WashScreen(
      colors: colors,
      title: 'You',
      subtitle: 'Your progress stays on this device.',
      children: [
        AppCard(
          colors: colors,
          child: Row(
            children: [
              stat('${journey.streak(now)}', 'Day streak'),
              stat('${journey.ayahsHeld}', 'Ayahs held'),
              stat('${progress.totalPagesRead}', 'Pages read'),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.gap),
        AppGroup(
          colors: colors,
          children: [
            AppRow(
              colors: colors,
              icon: Icons.flag_rounded,
              title: 'Hifz plan',
              subtitle: '${planName(journey.plan)}, ${journey.plan.newPerDay} new a day',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlanScreen())),
            ),
            const LanguageRow(),
            AppRow(
              colors: colors,
              icon: Icons.workspace_premium_rounded,
              tint: AppTint.recent,
              title: 'Membership',
              subtitle: 'Standard, free',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlansScreen())),
            ),
            AppRow(
              colors: colors,
              icon: Icons.graphic_eq_rounded,
              tint: AppTint.teal,
              title: 'Tajweed hints',
              subtitle: 'On-device AI, free',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TajweedScreen())),
            ),
            AppRow(
              colors: colors,
              icon: Icons.info_outline_rounded,
              tint: AppTint.plum,
              title: 'AI notice',
              subtitle: 'In 23 languages',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AiNoticeScreen())),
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
              icon: Icons.track_changes_rounded,
              tint: AppTint.fresh,
              title: 'Reading goal',
              subtitle: goalTitle(progress.dailyGoal),
              onTap: () => showGoalSheet(context),
            ),
            AppRow(
              colors: colors,
              icon: Icons.tune_rounded,
              tint: AppTint.older,
              title: 'Reading options',
              subtitle: 'Word by word, translation, text size',
              onTap: () => showReaderSettings(context),
            ),
            AppRow(
              colors: colors,
              icon: Icons.auto_awesome_mosaic_rounded,
              tint: AppTint.plum,
              title: 'Mushaf style',
              subtitle: 'Page frame, surah header, ayah marker',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => QuranDressingScreen(
                  previewPageNumber: ref.read(quranPageProvider).currentPage,
                ),
              )),
            ),
            AppRow(
              colors: colors,
              icon: Icons.download_rounded,
              tint: AppTint.teal,
              title: 'Offline audio',
              subtitle: 'Surahs and reciters',
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const DownloadManagerScreen())),
            ),
            AppRow(
              colors: colors,
              icon: Icons.key_rounded,
              tint: AppTint.recent,
              title: 'Gemini API key',
              subtitle: settings.geminiApiKey.isEmpty ? 'Not set' : 'Saved on this device',
              onTap: () => GeminiKeyDialog.show(context, ref, audioSync: false),
            ),
            AppRow(
              colors: colors,
              icon: Icons.keyboard_rounded,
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

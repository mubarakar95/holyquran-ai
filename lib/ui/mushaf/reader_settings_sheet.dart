import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';
import '../settings/language_screen.dart';
import '../settings/quran_dressing_screen.dart';

Future<void> showReaderSettings(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const FractionallySizedBox(heightFactor: 0.82, child: _ReaderSettings()),
  );
}

class _ReaderSettings extends ConsumerWidget {
  const _ReaderSettings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final colors = AppColors.fromMode(settings.theme);
    final quran = ref.watch(quranPageProvider);
    final pages = ref.read(quranPageProvider.notifier);
    final prefs = ref.read(settingsProvider.notifier);

    Widget toggle(IconData icon, String title, String subtitle, bool value, VoidCallback onChanged) {
      return AppRow(
        colors: colors,
        icon: icon,
        title: title,
        subtitle: subtitle,
        onTap: onChanged,
        trailing: Switch(value: value, onChanged: (_) => onChanged()),
      );
    }

    Widget label(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
          child: Text(text, style: AppText.eyebrow(colors.muted)),
        );

    return ListView(
      padding: EdgeInsets.fromLTRB(20, 24, 20, MediaQuery.paddingOf(context).bottom + 24),
      children: [
        Text('Reading options', style: AppText.display(colors.foreground, size: 26)),
        label('Theme'),
        PillSegments<AppThemeMode>(
          colors: colors,
          options: const {
            AppThemeMode.light: 'Light',
            AppThemeMode.creme: 'Creme',
            AppThemeMode.dark: 'Dark',
          },
          selected: settings.theme,
          onSelected: prefs.setTheme,
        ),
        label('Layout'),
        AppGroup(
          colors: colors,
          children: [
            const LanguageRow(),
            toggle(Icons.translate_rounded, 'Word by word', '${settings.language.wordLanguage.englishName} meanings under the Arabic', quran.showWordByWord,
                pages.toggleWordByWord),
            toggle(Icons.swipe_rounded, 'Swipe mode', 'Ayah-by-ayah word cards', quran.showSwipeWBW, pages.toggleSwipeWBW),
            toggle(Icons.subject_rounded, 'Translation', '${settings.language.englishName}, ayah by ayah', quran.showTranslation,
                pages.toggleTranslation),
            toggle(Icons.auto_stories_rounded, 'Two page mode', 'Open book spread', quran.twoPageMode, pages.toggleTwoPageMode),
            AppRow(
              colors: colors,
              icon: Icons.auto_awesome_mosaic_rounded,
              title: 'Mushaf style',
              subtitle: 'Page frame, surah header, ayah marker',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => QuranDressingScreen(previewPageNumber: quran.currentPage),
              )),
            ),
          ],
        ),
        label('Word meaning popup speed'),
        PillSegments<int>(
          colors: colors,
          options: const {0: 'Instant', 80: 'Fast', 200: 'Normal'},
          selected: settings.hoverDelay,
          onSelected: prefs.setHoverDelay,
        ),
        label('Word meaning size'),
        PillSegments<int>(
          colors: colors,
          options: const {14: 'Medium', 18: 'Large', 22: 'X-Large'},
          selected: settings.hoverFontSize,
          onSelected: prefs.setHoverFontSize,
        ),
        label('Arabic text size ${settings.arFontSize}%'),
        Slider(
          value: settings.arFontSize.toDouble(),
          min: 60,
          max: 200,
          onChanged: (value) => prefs.setArFontSize(value.toInt()),
        ),
        label('Meaning text size ${settings.mlFontSize}%'),
        Slider(
          value: settings.mlFontSize.toDouble(),
          min: 60,
          max: 200,
          onChanged: (value) => prefs.setMlFontSize(value.toInt()),
        ),
      ],
    );
  }
}

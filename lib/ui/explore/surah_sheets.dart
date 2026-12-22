import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/quran_types.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/audio_player_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/surah_provider.dart';
import '../common/app_ui.dart';
import '../common/qalam.dart';
import '../settings/language_screen.dart';

enum AyahAction { play, repeat, recite, mushaf, copy }

/// What can be done with one ayah.
Future<AyahAction?> showAyahSheet(BuildContext context, {required String title, required int page}) {
  return showModalBottomSheet<AyahAction>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => Consumer(builder: (context, ref, _) {
      final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
      Widget row(IconData icon, Color tint, String title, String subtitle, AyahAction action) => AppRow(
            colors: colors,
            icon: icon,
            tint: tint,
            title: title,
            subtitle: subtitle,
            onTap: () => Navigator.of(sheet).pop(action),
          );
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 24, 16, MediaQuery.paddingOf(context).bottom + 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 14),
              child: Text(title, style: AppText.display(colors.foreground, size: 24)),
            ),
            AppGroup(
              colors: colors,
              children: [
                row(Qalam.play, AppTint.fresh, 'Play from here', 'On to the end of the surah', AyahAction.play),
                row(Qalam.repeatOne, AppTint.recent, 'Repeat this ayah', 'Over and over, to learn it',
                    AyahAction.repeat),
                row(Qalam.mic, AppTint.rose, 'Recite it from memory', 'The page is hidden while you recite',
                    AyahAction.recite),
                row(Qalam.mushaf, AppTint.older, 'Open in the Mushaf', 'Page $page', AyahAction.mushaf),
                row(Qalam.paste, AppTint.plum, 'Copy', 'The Arabic and its meaning', AyahAction.copy),
              ],
            ),
          ],
        ),
      );
    }),
  );
}

/// How the surah looks and who recites it.
Future<void> showSurahOptions(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const FractionallySizedBox(heightFactor: 0.82, child: _SurahOptions()),
  );
}

class _SurahOptions extends ConsumerWidget {
  const _SurahOptions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final colors = AppColors.fromMode(settings.theme);
    final prefs = ref.read(settingsProvider.notifier);
    final player = ref.read(audioPlayerProvider.notifier);
    final (reciter, speed, repeat, mode) = ref.watch(
      audioPlayerProvider.select((s) => (s.reciter, s.arabicPlaybackRate, s.repeatMode, s.audioMode)),
    );

    Widget label(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
          child: Text(text, style: AppText.eyebrow(colors.foreground.withValues(alpha: 0.75)).copyWith(fontSize: 13)),
        );

    return ListView(
      padding: EdgeInsets.fromLTRB(20, 24, 20, MediaQuery.paddingOf(context).bottom + 24),
      children: [
        Text('Reading options', style: AppText.display(colors.foreground, size: 26)),
        label('With the Arabic'),
        PillSegments<SurahView>(
          colors: colors,
          options: const {SurahView.meaning: 'Meaning', SurahView.words: 'Word by word', SurahView.arabic: 'Nothing'},
          selected: ref.watch(surahViewProvider),
          onSelected: ref.read(surahViewProvider.notifier).show,
        ),
        const SizedBox(height: AppSpace.gap),
        AppGroup(colors: colors, children: const [LanguageRow()]),
        label('Arabic size, ${settings.arFontSize}%'),
        Slider(
          value: settings.arFontSize.toDouble(),
          min: 60,
          max: 200,
          onChanged: (value) => prefs.setArFontSize(value.toInt()),
        ),
        label('Meaning size, ${settings.mlFontSize}%'),
        Slider(
          value: settings.mlFontSize.toDouble(),
          min: 60,
          max: 200,
          onChanged: (value) => prefs.setMlFontSize(value.toInt()),
        ),
        if (settings.language.audio != null) ...[
          label('Hear'),
          PillSegments<AudioMode>(
            colors: colors,
            options: {
              AudioMode.arabic: 'Arabic',
              AudioMode.translation: settings.language.englishName,
              AudioMode.both: 'Both',
            },
            selected: mode,
            onSelected: player.setAudioMode,
          ),
        ],
        label('Repeat'),
        PillSegments<QuranRepeatMode>(
          colors: colors,
          options: const {
            QuranRepeatMode.none: 'Off',
            QuranRepeatMode.ayah: 'Each ayah',
            QuranRepeatMode.page: 'The surah',
          },
          selected: repeat,
          onSelected: player.setRepeatMode,
        ),
        label('Speed'),
        PillSegments<double>(
          colors: colors,
          options: {0.75: '0.75', 1.0: '1', 1.25: '1.25', 1.5: '1.5', 2.0: '2'},
          selected: speed,
          onSelected: player.setArabicSpeed,
        ),
        label('Reciter'),
        AppGroup(
          colors: colors,
          children: [
            for (final one in RECITERS)
              AppRow(
                colors: colors,
                icon: Qalam.sound,
                title: one.name,
                subtitle: one.arabicName,
                trailing: Icon(
                  one.id == reciter.id ? Qalam.checkCircle : Qalam.circle,
                  size: 22,
                  color: one.id == reciter.id ? colors.accent : colors.muted,
                ),
                onTap: () => player.setReciter(one),
              ),
          ],
        ),
        label('Theme'),
        PillSegments<AppThemeMode>(
          colors: colors,
          options: const {AppThemeMode.light: 'Light', AppThemeMode.creme: 'Creme', AppThemeMode.dark: 'Dark'},
          selected: settings.theme,
          onSelected: prefs.setTheme,
        ),
      ],
    );
  }
}

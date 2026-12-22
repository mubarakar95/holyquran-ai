import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/quran_types.dart';
import '../../core/models/surah_pages.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/audio_player_provider.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../common/motion.dart';
import '../common/qalam.dart';
import '../explore/ayah_card.dart';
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
    final (view, twoPages, page) = ref.watch(quranPageProvider.select((s) => (s.view, s.twoPageMode, s.currentPage)));
    final pages = ref.read(quranPageProvider.notifier);
    final prefs = ref.read(settingsProvider.notifier);
    final player = ref.read(audioPlayerProvider.notifier);
    final (reciter, speed, repeat, mode, byClause) = ref.watch(
      audioPlayerProvider.select((s) => (s.reciter, s.arabicPlaybackRate, s.repeatMode, s.audioMode, s.segmentedMode)),
    );
    final aura = auraOfSurah(surahForPage(page));
    final language = settings.language;

    Widget label(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
          child: Text(text, style: AppText.eyebrow(colors.foreground.withValues(alpha: 0.75)).copyWith(fontSize: 13)),
        );

    Widget looks(ReaderView one, String title) => Expanded(
          child: _ViewTile(
            colors: colors,
            aura: aura,
            view: one,
            title: title,
            selected: one == view,
            onTap: () => pages.showAs(one),
          ),
        );

    return ListView(
      padding: EdgeInsets.fromLTRB(20, 24, 20, MediaQuery.paddingOf(context).bottom + 24),
      children: [
        Text('Reading options', style: AppText.display(colors.foreground, size: 26)),
        label('The page'),
        Row(children: [
          looks(ReaderView.page, 'Mushaf'),
          const SizedBox(width: AppSpace.gap),
          looks(ReaderView.words, 'With word meanings'),
        ]),
        const SizedBox(height: AppSpace.gap),
        Row(children: [
          looks(ReaderView.ayahs, 'Ayah by ayah'),
          const SizedBox(width: AppSpace.gap),
          looks(ReaderView.cards, 'Word cards'),
        ]),
        const SizedBox(height: AppSpace.gap),
        AppGroup(
          colors: colors,
          children: [
            AppRow(
              colors: colors,
              icon: Qalam.ornament,
              title: 'Mushaf style',
              subtitle: 'Page frame, surah header, ayah marker',
              onTap: () => Navigator.of(context).push(OpenRoute(
                builder: (_) => QuranDressingScreen(previewPageNumber: page),
              )),
            ),
            const LanguageRow(),
            AppRow(
              colors: colors,
              icon: Qalam.read,
              title: 'Two pages side by side',
              subtitle: 'An open book, for wide screens',
              onTap: pages.toggleTwoPageMode,
              trailing: Switch(value: twoPages, onChanged: (_) => pages.toggleTwoPageMode()),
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
        if (language.audio != null) ...[
          label('Hear'),
          PillSegments<AudioMode>(
            colors: colors,
            options: {
              AudioMode.arabic: 'Arabic',
              AudioMode.translation: language.englishName,
              AudioMode.both: 'Both',
            },
            selected: mode,
            onSelected: player.setAudioMode,
          ),
          // Only the Malayalam recording is matched to the Arabic part by part.
          if (mode == AudioMode.both && language.code == 'ml') ...[
            const SizedBox(height: AppSpace.gap),
            AppGroup(
              colors: colors,
              children: [
                AppRow(
                  colors: colors,
                  icon: Qalam.link,
                  title: 'Part by part',
                  subtitle: 'The meaning after each part of the ayah',
                  onTap: player.toggleSegmentedMode,
                  trailing: Switch(value: byClause, onChanged: (_) => player.toggleSegmentedMode()),
                ),
              ],
            ),
          ],
        ],
        label('Repeat'),
        PillSegments<QuranRepeatMode>(
          colors: colors,
          options: const {
            QuranRepeatMode.none: 'Off',
            QuranRepeatMode.ayah: 'Each ayah',
            QuranRepeatMode.page: 'The page',
          },
          selected: repeat,
          onSelected: player.setRepeatMode,
        ),
        label('Speed'),
        PillSegments<double>(
          colors: colors,
          options: {0.75: '0.75', 1.0: '1', 1.25: '1.25', 1.5: '1.5', 2.0: '2'},
          selected: speed,
          onSelected: (speed) {
            player.setArabicSpeed(speed);
            if (language.audio != null) player.setMalayalamSpeed(speed);
          },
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
        label('Size of a tapped word\'s meaning'),
        PillSegments<int>(
          colors: colors,
          options: const {14: 'Medium', 18: 'Large', 22: 'X-Large'},
          selected: settings.hoverFontSize,
          onSelected: prefs.setHoverFontSize,
        ),
        // The mushaf page is set as printed. Only the lists can be larger.
        if (view == ReaderView.ayahs || view == ReaderView.cards) ...[
          label('Arabic size, ${settings.arFontSize}%'),
          Slider(
            value: settings.arFontSize.toDouble(),
            min: 60,
            max: 200,
            onChanged: (value) => prefs.setArFontSize(value.toInt()),
          ),
        ],
        if (view != ReaderView.page) ...[
          label('Meaning size, ${settings.mlFontSize}%'),
          Slider(
            value: settings.mlFontSize.toDouble(),
            min: 60,
            max: 200,
            onChanged: (value) => prefs.setMlFontSize(value.toInt()),
          ),
        ],
      ],
    );
  }
}

/// A way to set out the page, with a small drawing of it.
class _ViewTile extends StatelessWidget {
  final AppColors colors;
  final Aura aura;
  final ReaderView view;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  const _ViewTile({
    required this.colors,
    required this.aura,
    required this.view,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ink = selected ? Aura.ink : colors.foreground;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: GlassChoice(
        colors: colors,
        lit: selected ? aura : null,
        radius: 24,
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
        onTap: onTap,
        child: Column(
          children: [
            CustomPaint(size: const Size(double.infinity, 58), painter: _ViewPainter(view, ink)),
            const SizedBox(height: 10),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: ink),
            ),
          ],
        ),
      ),
    );
  }
}

class _ViewPainter extends CustomPainter {
  final ReaderView view;
  final Color ink;
  const _ViewPainter(this.view, this.ink);

  @override
  void paint(Canvas canvas, Size size) {
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = ink.withValues(alpha: 0.65);
    final line = Paint()
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = ink;
    final faint = Paint()
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = ink.withValues(alpha: 0.5);
    final middle = size.center(Offset.zero);
    void pane(Rect at, double radius) =>
        canvas.drawRSuperellipse(RSuperellipse.fromRectAndRadius(at, Radius.circular(radius)), frame);
    void across(double left, double right, double y, Paint paint) =>
        canvas.drawLine(Offset(left, y), Offset(right, y), paint);

    switch (view) {
      case ReaderView.page || ReaderView.words:
        final sheet = Rect.fromCenter(center: middle, width: 40, height: 56);
        pane(sheet, 6);
        final words = view == ReaderView.words;
        for (var y = sheet.top + 9; y < sheet.bottom - 5; y += words ? 11.5 : 7.8) {
          across(sheet.left + 8, sheet.right - 8, y, line);
          if (!words) continue;
          for (final x in const [8.0, 16.5, 25.0]) {
            across(sheet.left + x, sheet.left + x + 5, y + 5, faint);
          }
        }
      case ReaderView.ayahs:
        for (final top in const [0.0, 30.0]) {
          final card = Rect.fromCenter(center: Offset(middle.dx, top + 14), width: 76, height: 26);
          pane(card, 8);
          across(card.left + 22, card.right - 9, card.top + 9, line);
          across(card.left + 9, card.right - 22, card.top + 18, faint);
        }
      case ReaderView.cards:
        final card = Rect.fromCenter(center: middle, width: 58, height: 54);
        for (final side in const [-1, 1]) {
          final x = middle.dx + side * 39;
          canvas.drawLine(Offset(x, 14), Offset(x, 44), frame);
        }
        pane(card, 10);
        for (var y = card.top + 12; y < card.bottom - 6; y += 15) {
          across(card.right - 24, card.right - 9, y, line);
          across(card.left + 9, card.left + 22, y, faint);
        }
    }
  }

  @override
  bool shouldRepaint(_ViewPainter old) => old.view != view || old.ink != ink;
}

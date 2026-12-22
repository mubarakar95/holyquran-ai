import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/ayah_ink.dart';
import '../../core/models/qcf4_models.dart';
import '../../core/models/quran_types.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_tab_provider.dart';
import '../../providers/audio_player_provider.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/surah_provider.dart';
import '../../providers/timing_report_provider.dart';
import '../common/app_ui.dart';
import '../common/light.dart';
import '../common/qalam.dart';
import '../common/report_timing_dialog.dart';
import '../explore/ayah_card.dart';
import '../explore/ayah_ink_view.dart';
import '../explore/surah_screen.dart';

/// One ayah, held up from the mushaf page: what to do with it, what it means,
/// and its words.
class AyahSheetWidget extends ConsumerStatefulWidget {
  final String verseKey;
  final VoidCallback onClose;

  const AyahSheetWidget({
    super.key,
    required this.verseKey,
    required this.onClose,
  });

  @override
  ConsumerState<AyahSheetWidget> createState() => _AyahSheetWidgetState();
}

class _AyahSheetWidgetState extends ConsumerState<AyahSheetWidget> {
  /// Words pointed out, from 1, by themselves or as a part of the translation.
  Set<int> _picked = const {};
  double _down = 0;

  void _pick(Set<int> words) {
    HapticFeedback.selectionClick();
    setState(() => _picked = _picked.containsAll(words) ? const {} : words);
  }

  void _play({AudioMode? mode, bool repeat = false}) {
    final player = ref.read(audioPlayerProvider.notifier);
    player.setRepeatMode(repeat ? QuranRepeatMode.ayah : QuranRepeatMode.none);
    ref.read(quranPageProvider.notifier).setHighlightVerseKey(widget.verseKey);
    player.playAyah(widget.verseKey, modeOverride: mode);
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final key = widget.verseKey;
    final [surah, ayah] = key.split(':').map(int.parse).toList();
    final settings = ref.watch(settingsProvider);
    final language = settings.language;
    final colors = AppColors.fromMode(settings.theme);
    final aura = auraOfSurah(surah);
    final page = ref.watch(quranPageProvider.select((s) => s.currentPage));
    final spread = ref.watch(quranPageProvider.select((s) => s.twoPageMode));
    // In a spread the ayah may be on the second page.
    final AyahInk? ink = ref.watch(pageInkProvider(page)).valueOrNull?[key] ??
        (spread && page < 604 ? ref.watch(pageInkProvider(page + 1)).valueOrNull : null)?[key];
    final words = (ref.watch(surahWordsProvider(surah)).valueOrNull ?? const {})[key] ?? const <String>[];
    final meaning = (ref.watch(surahTranslationProvider(surah)).valueOrNull ?? const {})[key] ?? '';
    final parts = ref.watch(pageAlignmentsProvider(page)).valueOrNull?[key] ?? const [];
    final reported = ref.watch(timingReportProvider).isAyahReported(key);
    final ground = colors.isDark ? const Color(0xFF17141D) : colors.background;

    Widget label(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(6, 20, 6, 8),
          child: Text(text, style: AppText.eyebrow(colors.foreground.withValues(alpha: 0.75)).copyWith(fontSize: 13)),
        );

    Widget act(IconData icon, String title, VoidCallback onTap) => Expanded(
          child: Semantics(
            container: true,
            button: true,
            child: GlassChoice(
              colors: colors,
              radius: 22,
              padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
              onTap: onTap,
              child: Column(
                children: [
                  QalamIcon(icon, size: 24, color: colors.foreground, nuqta: aura.mid),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      title,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: colors.foreground),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
    const gap = SizedBox(width: AppSpace.gap);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: Ambient.moves(context) ? 1 : 0, end: 0),
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => FractionalTranslation(
        translation: Offset(0, t),
        child: Transform.translate(offset: Offset(0, _down), child: child),
      ),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.78),
        clipBehavior: Clip.antiAlias,
        decoration: ShapeDecoration(
          shape: const RoundedSuperellipseBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(36))),
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              Color.alphaBlend(aura.edge.withValues(alpha: colors.isDark ? 0.2 : 0.6), ground),
              Color.alphaBlend(aura.shift.withValues(alpha: colors.isDark ? 0.08 : 0.42), ground),
              ground,
            ],
            stops: const [0, 0.4, 1],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drawn down from here, the sheet goes away.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: (d) => setState(() => _down = (_down + d.delta.dy).clamp(0, 400)),
              onVerticalDragEnd: (d) {
                if (_down > 60 || (d.primaryVelocity ?? 0) > 250) return widget.onClose();
                setState(() => _down = 0);
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 10, 10, 6),
                child: Column(
                  children: [
                    Container(
                      width: 40,
                      height: 5,
                      margin: const EdgeInsets.only(right: 12, bottom: 8),
                      decoration: ShapeDecoration(
                        shape: const StadiumBorder(),
                        color: colors.foreground.withValues(alpha: 0.28),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${SURAH_NAMES[surah]!.englishName}, ayah $ayah',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.display(colors.foreground, size: 24),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: widget.onClose,
                          icon: QalamIcon(Qalam.close, size: 22, color: colors.foreground),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.viewPaddingOf(context).bottom + 20),
                children: [
                  Row(children: [
                    act(Qalam.play, 'Play', () => _play(mode: AudioMode.arabic)),
                    gap,
                    act(Qalam.repeatOne, 'Repeat', () => _play(mode: AudioMode.arabic, repeat: true)),
                    gap,
                    act(Qalam.mic, 'Recite', () {
                      widget.onClose();
                      ref.read(readerIntentProvider.notifier).state = (task: ReaderTask.reciteHidden, verseKey: key);
                    }),
                  ]),
                  const SizedBox(height: AppSpace.gap),
                  Row(children: [
                    act(Qalam.read, 'In the surah', () {
                      final navigator = Navigator.of(context);
                      widget.onClose();
                      SurahScreen.open(navigator.context, surah, ayah: ayah);
                    }),
                    gap,
                    if (language.audio != null) ...[
                      act(Qalam.sound, 'Hear ${language.englishName}', () => _play(mode: AudioMode.translation)),
                      gap,
                    ],
                    act(Qalam.paste, 'Copy', () async {
                      final text = await ref.read(surahTextProvider(surah).future);
                      await Clipboard.setData(ClipboardData(
                        text: [text.ayahs[ayah - 1], if (meaning.isNotEmpty) meaning, '($key)'].join('\n\n'),
                      ));
                      if (!context.mounted) return;
                      ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Ayah copied')));
                      widget.onClose();
                    }),
                  ]),
                  const SizedBox(height: AppSpace.gap),
                  AppCard(
                    colors: colors,
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (ink != null)
                          AyahInkView(
                            ink: ink,
                            size: 1.4 * settings.arFontSize / 100,
                            colours: InkColours(
                              text: colors.foreground,
                              waiting: colors.foreground,
                              ring: Color.lerp(aura.mid, colors.foreground, colors.isDark ? 0.35 : 0.12)!,
                              label: colors.foreground.withValues(alpha: 0.8),
                            ),
                            labels: words.isEmpty ? null : words,
                            labelDirection: language.wordLanguage.rightToLeft ? TextDirection.rtl : TextDirection.ltr,
                            labelStyle: TextStyle(
                              fontSize: 13 * settings.mlFontSize / 100,
                              height: 1.2,
                              fontWeight: FontWeight.w500,
                            ),
                            spoken: [for (final word in _picked) word - 1],
                            onWord: (word) => _pick({word + 1}),
                          ),
                        if (_picked.isNotEmpty)
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton.icon(
                              onPressed: () {
                                final word = _picked.reduce((a, b) => a < b ? a : b) - 1;
                                ref.read(audioPlayerProvider.notifier).seekToWord(key, word);
                              },
                              style: TextButton.styleFrom(foregroundColor: colors.foreground),
                              icon: const Icon(Qalam.sound, size: 20),
                              label: const Text('Hear from here'),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (meaning.isNotEmpty) ...[
                    label('Translation, ${language.translator}'),
                    AppCard(
                      colors: colors,
                      padding: const EdgeInsets.all(18),
                      // Where the translation is matched to the Arabic, its parts
                      // point out their words.
                      child: Text.rich(
                        parts.isEmpty
                            ? TextSpan(text: meaning)
                            : TextSpan(children: [
                                for (final part in parts)
                                  WidgetSpan(
                                    alignment: PlaceholderAlignment.middle,
                                    child: GestureDetector(
                                      onTap: () => _pick(part.arabicPositions.toSet()),
                                      child: AnimatedContainer(
                                        duration: const Duration(milliseconds: 180),
                                        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(8),
                                          color: _picked.isNotEmpty && part.arabicPositions.any(_picked.contains)
                                              ? aura.mid.withValues(alpha: 0.24)
                                              : aura.mid.withValues(alpha: 0),
                                        ),
                                        child: Text(
                                          part.phrase,
                                          style: TextStyle(
                                            fontSize: 16 * settings.mlFontSize / 100,
                                            height: 1.4,
                                            color: colors.foreground,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ]),
                        textDirection: language.rightToLeft ? TextDirection.rtl : TextDirection.ltr,
                        style: TextStyle(
                          fontSize: 16 * settings.mlFontSize / 100,
                          height: 1.5,
                          color: colors.foreground,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton.icon(
                      onPressed: () => ReportTimingDialog.show(context, verseKey: key),
                      icon: Icon(Qalam.flag, size: 18, color: reported ? aura.mid : colors.foreground),
                      label: Text(
                        reported ? 'Timing reported, under review' : 'Report a timing problem',
                        style: TextStyle(color: colors.foreground),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

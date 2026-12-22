import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/surah_pages.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/audio_player_provider.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/surah_provider.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../common/light.dart';
import '../common/qalam.dart';
import 'ayah_ink_view.dart';

/// Surahs from Makkah glow like clay, those from Madinah green.
Aura auraOfSurah(int surah) => MADINAN_SURAHS.contains(surah) ? Aura.sage : Aura.clay;

/// The dark behind white writing. Light blurs further on a large card, so there
/// the dark reaches further too, to keep the words off the bright rim.
class _Behind extends AuraCore {
  const _Behind();

  @override
  Rect within(Size card) => AuraInset(20 - 0.11 * min(card.shortestSide, 340)).within(card);
}

/// One ayah on clear glass. While it is recited the glass is lit from behind.
class AyahCard extends ConsumerStatefulWidget {
  final AppColors colors;
  final Aura aura;
  final SurahText text;
  final int ayah;
  final SurahView view;

  /// Where the cards on screen can be found.
  final Map<int, BuildContext>? cards;
  final VoidCallback onPlay;
  final ValueChanged<int> onWord;
  final VoidCallback onMore;
  final void Function(RenderBox box, Rect line)? onLine;

  /// Where it stands apart from its surah: the name to go by, a translation for
  /// when the reader's own can't be had, and what [onMore] does.
  final String? name;
  final String? fallback;
  final (IconData, String)? more;

  const AyahCard({
    super.key,
    required this.colors,
    required this.aura,
    required this.text,
    required this.ayah,
    required this.view,
    this.cards,
    required this.onPlay,
    required this.onWord,
    required this.onMore,
    this.onLine,
    this.name,
    this.fallback,
    this.more,
  });

  @override
  ConsumerState<AyahCard> createState() => _CardState();
}

class _CardState extends ConsumerState<AyahCard> {
  int? _picked;

  @override
  void initState() {
    super.initState();
    widget.cards?[widget.ayah] = context;
  }

  @override
  void dispose() {
    if (widget.cards?[widget.ayah] == context) widget.cards?.remove(widget.ayah);
    super.dispose();
  }

  void _pick(int word) {
    HapticFeedback.selectionClick();
    setState(() => _picked = _picked == word ? null : word);
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final aura = widget.aura;
    final view = widget.view;
    final key = widget.text.key(widget.ayah);
    final settings = ref.watch(settingsProvider);
    final now = ref.watch(audioPlayerProvider.select((s) => s.currentVerseKey == key));
    final playing = now && ref.watch(audioPlayerProvider.select((s) => s.isPlaying));
    final word = now
        ? ref.watch(quranPageProvider.select((s) => s.highlightWord?.verseKey == key ? s.highlightWord : null))
        : null;
    final written = ref.watch(pageInkProvider(widget.text.pageOf(widget.ayah)));
    final ink = written.valueOrNull?[key];
    final needsWords = view == SurahView.words || _picked != null;
    final surah = widget.text.number;
    final words = needsWords ? (ref.watch(surahWordsProvider(surah)).valueOrNull ?? const {})[key] : null;
    final meanings = view == SurahView.meaning ? ref.watch(surahTranslationProvider(surah)) : null;
    final meaning = meanings == null || meanings.isLoading ? null : meanings.valueOrNull?[key] ?? widget.fallback;

    final size = settings.arFontSize /
        100 *
        switch (view) { SurahView.meaning => 1.5, SurahView.words => 1.4, SurahView.arabic => 1.62 };
    final page = InkColours(
      text: colors.foreground,
      waiting: colors.foreground,
      ring: Color.lerp(aura.mid, colors.foreground, colors.isDark ? 0.35 : 0.12)!,
      label: colors.foreground.withValues(alpha: 0.78),
    );
    final lit = InkColours(
      text: Colors.white,
      waiting: Colors.white.withValues(alpha: 0.64),
      ring: aura.glow,
      label: Colors.white.withValues(alpha: 0.9),
    );

    return TweenAnimationBuilder<double>(
      tween: Tween(end: now ? 1 : 0),
      duration: Duration(milliseconds: Ambient.moves(context) ? 520 : 0),
      curve: Curves.easeOut,
      builder: (context, light, _) {
        final colours = InkColours.lerp(page, lit, light);
        return Stack(
          children: [
            if (light < 1)
              Positioned.fill(
                child: Opacity(opacity: 1 - light, child: AppCard(colors: colors, child: const SizedBox.expand())),
              ),
            if (light > 0)
              Positioned.fill(
                child: Opacity(
                  opacity: light,
                  child: AuraCard(aura: aura, core: const _Behind(), child: const SizedBox.expand()),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    label: widget.text.ayahs[widget.ayah - 1],
                    textDirection: TextDirection.rtl,
                    child: ink == null
                        ? _Plain(
                            text: widget.text.ayahs[widget.ayah - 1],
                            size: size,
                            // Only seen when the mushaf's own script can't be read.
                            color: written.hasError ? colours.text : Colors.transparent,
                          )
                        : AyahInkView(
                            ink: ink,
                            size: size,
                            colours: colours,
                            labels: view == SurahView.words ? words : null,
                            labelDirection:
                                settings.language.wordLanguage.rightToLeft ? TextDirection.rtl : TextDirection.ltr,
                            labelStyle: TextStyle(
                              fontSize: 13 * settings.mlFontSize / 100,
                              height: 1.2,
                              fontWeight: FontWeight.w500,
                            ),
                            spoken: word == null ? const [] : word.wordIndices ?? [word.wordIndex],
                            picked: _picked,
                            onWord: _pick,
                            onRing: widget.onMore,
                            onLine: widget.onLine,
                          ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: _picked == null || ink == null || _picked! >= ink.words.length
                        ? const SizedBox(width: double.infinity)
                        : _WordStrip(
                            colors: colors,
                            aura: aura,
                            word: ink.words[_picked!].text,
                            meaning: _meaningOf(words, _picked!),
                            language: settings.language.wordLanguage.englishName,
                            rightToLeft: settings.language.wordLanguage.rightToLeft,
                            onPlay: () => widget.onWord(_picked!),
                          ),
                  ),
                  if (meaning != null && meaning.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        meaning,
                        textDirection: settings.language.rightToLeft ? TextDirection.rtl : TextDirection.ltr,
                        style: TextStyle(
                          fontSize: 16 * settings.mlFontSize / 100,
                          height: 1.48,
                          color: Color.lerp(colors.foreground, Colors.white, light),
                        ),
                      ),
                    ),
                  const SizedBox(height: 4),
                  _foot(colours, aura, key, playing, ink?.sajdah ?? false, light),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// The meaning of a word, or of the ones it is joined with.
  static String? _meaningOf(List<String>? words, int at) {
    if (words == null) return null;
    for (var i = min(at, words.length - 1); i >= 0; i--) {
      if (words[i].trim().isNotEmpty) return words[i].trim();
    }
    return null;
  }

  Widget _foot(InkColours colours, Aura aura, String key, bool playing, bool sajdah, double light) {
    final faint = Color.lerp(widget.colors.foreground.withValues(alpha: 0.7), Colors.white, light)!;
    return Row(
      children: [
        Expanded(
          child: Text.rich(
            TextSpan(
              text: widget.name == null ? key : '${widget.name}  $key',
              children: [
                if (sajdah) const TextSpan(text: '  ·  Sajdah', style: TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
            style: AppText.eyebrow(faint).copyWith(fontSize: 13),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: playing ? 'Pause' : 'Play from ayah ${widget.ayah}',
          onPressed: playing ? ref.read(audioPlayerProvider.notifier).pause : widget.onPlay,
          icon: QalamIcon(playing ? Qalam.pause : Qalam.play, size: 21, color: faint, nuqta: colours.ring),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: widget.more?.$2 ?? 'More for ayah ${widget.ayah}',
          onPressed: widget.onMore,
          icon: QalamIcon(widget.more?.$1 ?? Qalam.more, size: 21, color: faint, nuqta: colours.ring),
        ),
      ],
    );
  }
}

/// The ayah in the app's Arabic font, which also holds its place until the
/// mushaf's script is ready.
class _Plain extends StatelessWidget {
  final String text;
  final double size;
  final Color color;
  const _Plain({required this.text, required this.size, required this.color});

  @override
  Widget build(BuildContext context) => Text(
        text,
        textDirection: TextDirection.rtl,
        textScaler: TextScaler.noScaling,
        style: TextStyle(fontFamily: 'Amiri', fontSize: 18.5 * size, height: 2.1, color: color),
      );
}

/// The word that was tapped: what it means, and how it sounds.
class _WordStrip extends StatelessWidget {
  final AppColors colors;
  final Aura aura;
  final String word;
  final String? meaning;
  final String language;
  final bool rightToLeft;
  final VoidCallback onPlay;

  const _WordStrip({
    required this.colors,
    required this.aura,
    required this.word,
    required this.meaning,
    required this.language,
    required this.rightToLeft,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(22)),
            gradient: LinearGradient(colors: [aura.shift, aura.edge]),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 7, 16, 7),
            child: Row(
              children: [
                Semantics(
                  container: true,
                  button: true,
                  label: 'Hear from this word',
                  onTap: onPlay,
                  excludeSemantics: true,
                  child: GestureDetector(onTap: onPlay, child: AuraKnob(Qalam.sound, size: 40, aura: aura)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    meaning ?? 'No $language meaning yet',
                    textDirection: rightToLeft && meaning != null ? TextDirection.rtl : TextDirection.ltr,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.25, color: Aura.ink),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  word,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(fontFamily: 'Amiri', fontSize: 24, height: 1.6, color: Aura.ink),
                ),
              ],
            ),
          ),
        ),
      );
}

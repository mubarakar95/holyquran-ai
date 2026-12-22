import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/qcf4_models.dart';
import '../../core/services/ask_service.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/audio_player_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/surah_provider.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../common/light.dart';
import '../common/motion.dart';
import '../common/qalam.dart';
import '../explore/ayah_card.dart';
import 'surah_ring.dart';

int surahOf(String verseKey) => int.parse(verseKey.split(':').first);
int ayahOf(String verseKey) => int.parse(verseKey.split(':').last);
String surahNameOf(String verseKey) => SURAH_NAMES[surahOf(verseKey)]!.englishName;

String count(int n, String one) => n == 1 ? '1 $one' : '$n ${one}s';

/// An answer: where in the Quran it is from, what it comes to in a few points,
/// and the ayahs themselves.
class AnswerView extends ConsumerStatefulWidget {
  final AppColors colors;
  final Aura aura;
  final String question;
  final AskAnswer answer;

  /// Plays the cited ayahs from this one on.
  final ValueChanged<String> onPlay;
  final void Function(String verseKey, int word) onWord;
  final VoidCallback onStop;
  final ValueChanged<String> onMushaf;
  final VoidCallback onNew;

  const AnswerView({
    super.key,
    required this.colors,
    required this.aura,
    required this.question,
    required this.answer,
    required this.onPlay,
    required this.onWord,
    required this.onStop,
    required this.onMushaf,
    required this.onNew,
  });

  @override
  ConsumerState<AnswerView> createState() => _AnswerViewState();
}

class _AnswerViewState extends ConsumerState<AnswerView> {
  late final Map<String, GlobalKey> _places = {for (final ayah in widget.answer.ayahs) ayah.key: GlobalKey()};

  void _goTo(String verseKey) {
    HapticFeedback.selectionClick();
    _places[verseKey]?.currentContext == null ? widget.onMushaf(verseKey) : _show(verseKey);
  }

  void _show(String verseKey) {
    final place = _places[verseKey]?.currentContext;
    if (place == null) return;
    Scrollable.ensureVisible(
      place,
      // Clear of the clock.
      alignment: 0.12,
      duration: Duration(milliseconds: Ambient.moves(context) ? 620 : 0),
      curve: Curves.easeInOutCubic,
    );
  }

  Future<void> _copy() async {
    final answer = widget.answer;
    await Clipboard.setData(ClipboardData(
      text: [
        widget.question,
        for (final point in answer.points) '- ${point.text} (${point.refs.join(', ')})',
        answer.notice,
      ].join('\n\n'),
    ));
    if (mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Answer copied')));
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final answer = widget.answer;
    final surahs = {for (final ayah in answer.ayahs) surahOf(ayah.key)};
    final playing = ref.watch(
      audioPlayerProvider.select((s) => s.isPlaying && _places.containsKey(s.currentVerseKey)),
    );
    // The page keeps up as the recitation goes from one ayah to the next.
    ref.listen(audioPlayerProvider.select((s) => s.isPlaying ? s.currentVerseKey : null), (before, now) {
      if (before != null && now != null && before != now) _show(now);
    });
    final size = ref.watch(settingsProvider.select((s) => s.mlFontSize)) / 100;

    return RevealGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: Reveal.all([
          _Head(aura: widget.aura, question: widget.question, ayahs: answer.ayahs.length, surahs: surahs),
          const SizedBox(height: AppSpace.gap),
          AppCard(
            colors: colors,
            padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, point) in answer.points.indexed) ...[
                  if (i > 0) const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider(height: 1)),
                  Text(
                    point.text,
                    style: TextStyle(fontSize: 17 * size, height: 1.42, color: colors.foreground),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [for (final key in point.refs) _Source(verseKey: key, onTap: () => _goTo(key))],
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 14, 6, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Qalam.info, size: 19, color: colors.foreground),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    answer.notice,
                    style: TextStyle(fontSize: 14, height: 1.4, color: colors.foreground),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 20, 0, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    answer.ayahs.length == 1 ? 'The ayah' : 'The ayahs',
                    style: AppText.title(colors.foreground),
                  ),
                ),
                TextButton.icon(
                  onPressed: playing ? widget.onStop : () => widget.onPlay(answer.ayahs.first.key),
                  icon: Icon(playing ? Qalam.stop : Qalam.headphones, size: 20),
                  label: Text(playing ? 'Stop' : 'Listen'),
                ),
              ],
            ),
          ),
          for (final ayah in answer.ayahs)
            Padding(
              key: _places[ayah.key],
              padding: const EdgeInsets.only(bottom: AppSpace.gap),
              child: _Ayah(
                colors: colors,
                ayah: ayah,
                onPlay: () => widget.onPlay(ayah.key),
                onWord: (word) => widget.onWord(ayah.key, word),
                onMushaf: () => widget.onMushaf(ayah.key),
              ),
            ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: TextButton.icon(
                  onPressed: _copy,
                  icon: const Icon(Qalam.paste, size: 20),
                  label: const Text('Copy answer'),
                ),
              ),
              Flexible(
                child: TextButton.icon(
                  onPressed: widget.onNew,
                  icon: const Icon(Qalam.add, size: 20),
                  label: const Text('New question'),
                ),
              ),
            ],
          ),
        ]),
      ),
    );
  }
}

/// The question, beside the ring with its surahs lit.
class _Head extends StatelessWidget {
  final Aura aura;
  final String question;
  final int ayahs;
  final Set<int> surahs;

  const _Head({required this.aura, required this.question, required this.ayahs, required this.surahs});

  static const _ring = 128.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          // Too little room beside the ring for words of this size.
          final under = box.maxWidth - _ring < MediaQuery.textScalerOf(context).scale(190);
          final words = Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: under ? CrossAxisAlignment.center : CrossAxisAlignment.start,
            children: [
              Text(
                question,
                textAlign: under ? TextAlign.center : null,
                style: AppText.display(Aura.ink, size: question.length > 90 ? 17 : 21),
              ),
              const SizedBox(height: 8),
              Text(
                '${count(ayahs, 'ayah')} from ${count(surahs.length, 'surah')}',
                textAlign: under ? TextAlign.center : null,
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: Aura.ink),
              ),
            ],
          );
          final ring = SurahRing(
            size: _ring,
            cited: surahs,
            child: ExcludeSemantics(child: DotNumber('$ayahs', color: Colors.white, height: 34)),
          );
          return AuraCard(
            aura: aura,
            core: AuraSpot(x: under ? null : 16 + _ring / 2, y: 18 + _ring / 2, size: const Size.square(74)),
            padding: const EdgeInsets.fromLTRB(16, 18, 18, 18),
            child: under
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [Center(child: ring), const SizedBox(height: 12), words],
                  )
                : Row(
                    // The ring stays where its light is.
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ring,
                      const SizedBox(width: 18),
                      Expanded(
                        child: ConstrainedBox(constraints: const BoxConstraints(minHeight: _ring), child: words),
                      ),
                    ],
                  ),
          );
        },
      );
}

/// Names an ayah a point rests on, and goes to it.
class _Source extends StatelessWidget {
  final String verseKey;
  final VoidCallback onTap;
  const _Source({required this.verseKey, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final aura = auraOfSurah(surahOf(verseKey));
    return Semantics(
      container: true,
      button: true,
      hint: 'Shows the ayah',
      child: Springy(
        radius: AppRadius.pill,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 38),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: ShapeDecoration(
              shape: const StadiumBorder(),
              gradient: LinearGradient(colors: [aura.shift, aura.edge]),
            ),
            child: Text(
              '${surahNameOf(verseKey)} $verseKey',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Aura.ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// A cited ayah as the mushaf writes it, with its translation.
class _Ayah extends ConsumerWidget {
  final AppColors colors;
  final AskAyah ayah;
  final VoidCallback onPlay;
  final ValueChanged<int> onWord;
  final VoidCallback onMushaf;

  const _Ayah({
    required this.colors,
    required this.ayah,
    required this.onPlay,
    required this.onWord,
    required this.onMushaf,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surah = surahOf(ayah.key);
    final language = ref.watch(settingsProvider.select((s) => s.language));
    final own = language.code == 'ml' && ayah.ml.isNotEmpty ? ayah.ml : ayah.en;
    final text = ref.watch(surahTextProvider(surah)).valueOrNull;
    if (text == null) {
      return AppCard(
        colors: colors,
        padding: const EdgeInsets.all(20),
        child: Text(own, style: TextStyle(fontSize: 16, height: 1.48, color: colors.foreground)),
      );
    }
    return AyahCard(
      colors: colors,
      aura: auraOfSurah(surah),
      text: text,
      ayah: ayahOf(ayah.key),
      view: SurahView.meaning,
      name: surahNameOf(ayah.key),
      fallback: own,
      more: (Qalam.mushaf, 'Open ${ayah.key} in the Mushaf'),
      onPlay: onPlay,
      onWord: onWord,
      onMore: onMushaf,
    );
  }
}

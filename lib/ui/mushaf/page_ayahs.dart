import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/ayah_ink.dart';
import '../../core/models/qcf4_models.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/audio_player_provider.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/surah_provider.dart';
import '../common/light.dart';
import '../common/qalam.dart';
import '../explore/ayah_card.dart';
import '../explore/ayah_ink_view.dart';

/// The ayahs of one mushaf page, one under another with their meaning.
class PageAyahs extends ConsumerStatefulWidget {
  final int page;
  final AppColors colors;
  final EdgeInsets padding;

  const PageAyahs({super.key, required this.page, required this.colors, this.padding = EdgeInsets.zero});

  @override
  ConsumerState<PageAyahs> createState() => _PageAyahsState();
}

class _PageAyahsState extends ConsumerState<PageAyahs> {
  /// The cards on screen, by surah and ayah.
  final _cards = <int, Map<int, BuildContext>>{};

  void _bring(String? key) {
    if (key == null) return;
    final [surah, ayah] = key.split(':').map(int.parse).toList();
    final card = _cards[surah]?[ayah];
    if (card == null || !card.mounted) return;
    Scrollable.ensureVisible(
      card,
      alignment: 0.12,
      duration: Duration(milliseconds: Ambient.moves(context) ? 600 : 0),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final data = ref.watch(qvpPageProvider(widget.page)).valueOrNull;
    if (data == null) return const SizedBox.expand();
    final ayahs = {for (final a in data.ayahs) (surah: a.surah, ayah: a.ayah)}.toList();
    final player = ref.read(audioPlayerProvider.notifier);
    final pages = ref.read(quranPageProvider.notifier);
    ref.listen(audioPlayerProvider.select((s) => s.currentVerseKey), (_, key) => _bring(key));

    return ListView.builder(
      key: ValueKey(widget.page),
      padding: widget.padding,
      // The page is short, and any ayah of it may have to be brought into view.
      cacheExtent: 6000,
      itemCount: ayahs.length + 1,
      itemBuilder: (context, i) {
        if (i == ayahs.length) {
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (widget.page > 1)
                  TextButton.icon(
                    onPressed: pages.prevPage,
                    icon: const Icon(Qalam.arrowLeft, size: 18),
                    label: Text('Page ${widget.page - 1}'),
                  )
                else
                  const SizedBox(),
                if (widget.page < 604)
                  TextButton.icon(
                    onPressed: pages.nextPage,
                    iconAlignment: IconAlignment.end,
                    icon: const Icon(Qalam.arrowRight, size: 18),
                    label: Text('Page ${widget.page + 1}'),
                  ),
              ],
            ),
          );
        }
        final (:surah, :ayah) = ayahs[i];
        final text = ref.watch(surahTextProvider(surah)).valueOrNull;
        if (text == null) return const SizedBox(height: 160);
        final key = text.key(ayah);
        final name = ayah == 1 ? HeadingInk.name(data, surah) : null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (name != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 12, 0, 20),
                child: Semantics(
                  header: true,
                  label: 'Surah ${SURAH_NAMES[surah]!.name}',
                  child:
                      SizedBox(height: 40, child: Center(child: HeadingInkView(ink: name, color: colors.foreground))),
                ),
              ),
            AyahCard(
              colors: colors,
              aura: auraOfSurah(surah),
              text: text,
              ayah: ayah,
              view: SurahView.meaning,
              cards: _cards[surah] ??= {},
              onPlay: () => player.playAyah(key),
              onWord: (word) => player.seekToWord(key, word),
              onMore: () => pages.openAyahSheet(key),
            ),
            const SizedBox(height: AppSpace.gap),
          ],
        );
      },
    );
  }
}

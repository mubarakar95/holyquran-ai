import 'dart:math';
import 'dart:ui';

import 'qvp_models.dart';

/// One word as it is written in the mushaf, cut out of its page.
class InkWord {
  final String text;
  final List<Path> paths;

  /// Where its ink lies on the page.
  final Rect box;

  /// Its ink from the middle of its line, in the size of an ordinary page.
  final double top;
  final double bottom;
  final double width;

  /// Space the scribe left between it and the word before.
  final double gap;

  const InkWord({
    required this.text,
    required this.paths,
    required this.box,
    required this.top,
    required this.bottom,
    required this.width,
    required this.gap,
  });
}

/// An ayah in the mushaf's own hand, ready to be set in lines of any width.
class AyahInk {
  final List<InkWord> words;

  /// The ring that closes the ayah, and the number inside it.
  final InkWord ring;
  final InkWord number;

  /// The first two pages are written smaller. This brings them up to the rest.
  final double scale;

  /// Whether the mushaf marks a prostration here.
  final bool sajdah;

  const AyahInk({
    required this.words,
    required this.ring,
    required this.number,
    required this.scale,
    this.sajdah = false,
  });

  /// Lines are this far apart on an ordinary page.
  static const double pitch = 35.85;

  static double _pitchOf(QvpDecodedPage page) => page.pageNumber <= 2 ? 28.4 : pitch;

  /// Every ayah on [page]. In this mushaf no ayah runs on to the next page.
  static Map<String, AyahInk> of(QvpDecodedPage page) {
    final step = _pitchOf(page);
    final scale = pitch / step;
    final ink = page.getUiPaths();
    final written = <String, List<QvpWordData>>{};
    for (final word in page.words) {
      (written[word.verseKey] ??= []).add(word);
    }
    final marks = {
      for (final mark in page.decorations)
        if (mark.decoration == 0 && mark.nPaths >= 2 && mark.box != null && written.containsKey(mark.verseKey))
          mark.verseKey: mark,
    };
    if (marks.isEmpty) return const {};
    final sajdahs = {
      for (final mark in page.decorations)
        if (mark.decoration == 4) mark.verseKey,
    };

    // The rings sit on the middle of their lines, which are evenly spaced.
    final firsts = [
      for (final MapEntry(:key, value: mark) in marks.entries)
        (mark.box![1] + mark.box![3]) / 2 - written[key]!.last.lineIndex * step,
    ]..sort();
    final first = firsts[firsts.length ~/ 2];

    InkWord cut(String text, Iterable<int> paths, Rect box, double middle, double gap) => InkWord(
          text: text,
          paths: [for (final i in paths) ink[i]],
          box: box,
          top: (box.top - middle) * scale,
          bottom: (box.bottom - middle) * scale,
          width: box.width * scale,
          gap: gap,
        );

    final ayahs = <String, AyahInk>{};
    for (final MapEntry(:key, value: mark) in marks.entries) {
      final words = <InkWord>[];
      QvpWordData? before;
      for (final word in written[key]!) {
        final near = before != null && before.lineIndex == word.lineIndex;
        words.add(cut(
          word.text,
          [for (var i = word.firstPath; i < word.firstPath + word.nPaths; i++) i],
          Rect.fromLTRB(word.x0, word.y0, word.x1, word.y1),
          first + word.lineIndex * step,
          near ? min(6, (before.x0 - word.x1) * scale) : 2,
        ));
        before = word;
      }
      final around = Rect.fromLTRB(mark.box![0], mark.box![1], mark.box![2], mark.box![3]);
      final parts = [for (var i = mark.firstPath; i < mark.firstPath + mark.nPaths; i++) i];
      InkWord part(bool numeral) =>
          cut('', parts.where((i) => (page.paths[i].kind == 2) == numeral), around, around.center.dy, 5);
      ayahs[key] = AyahInk(
        words: words,
        ring: part(false),
        number: part(true),
        scale: scale,
        sajdah: sajdahs.contains(key),
      );
    }
    return ayahs;
  }
}

/// A heading of the mushaf: a surah's name, or the basmala over it.
class HeadingInk {
  final List<Path> paths;
  final Rect box;
  const HeadingInk(this.paths, this.box);

  static HeadingInk? _find(QvpDecodedPage page, int surah, int kind) {
    for (final mark in page.decorations) {
      if (mark.decoration != kind || mark.surah != surah || mark.box == null) continue;
      final ink = page.getUiPaths();
      final box = mark.box!;
      return HeadingInk(
        [for (var i = mark.firstPath; i < mark.firstPath + mark.nPaths; i++) ink[i]],
        Rect.fromLTRB(box[0], box[1], box[2], box[3]),
      );
    }
    return null;
  }

  static HeadingInk? name(QvpDecodedPage page, int surah) => _find(page, surah, 1);
  static HeadingInk? basmala(QvpDecodedPage page, int surah) => _find(page, surah, 2);

  /// What the surah's name means, which is written into its heading.
  static String? meaning(QvpDecodedPage page, int surah) {
    for (final mark in page.decorations) {
      if (mark.decoration != 1 || mark.surah != surah) continue;
      final parts = mark.text.split('|');
      return parts.length > 2 ? parts[2] : null;
    }
    return null;
  }
}

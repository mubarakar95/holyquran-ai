import '../models/recitation.dart';

/// How one recited range went, from the checker's final word.
class RecitationResult {
  /// Words in the range.
  final int words;

  /// Words wrong, left out or never reached, plus one for each extra word.
  final int slips;

  /// Words of the range that were wrong, left out or never reached.
  final Set<WordRef> marked;

  /// False when the checker heard nothing at all: no word reached and no
  /// mistake. That is a microphone or noise problem, not a wrong answer.
  final bool heardAnything;

  const RecitationResult({
    required this.words,
    required this.slips,
    required this.marked,
    required this.heardAnything,
  });

  /// The share of the range recited cleanly, 0 to 1.
  double get score => words == 0 ? 0 : (words - slips).clamp(0, words) / words;
}

/// Scores a take of [surah] over the ayahs in [wordsPerAyah] (ayah number to
/// word count).
///
/// A word counts against the reciter when a mistake covers it or when the
/// checker never reached it. The checker confirms a word only once it hears
/// the next one, so the last word of a range can never be confirmed: it is
/// taken as reached when the word before it was.
RecitationResult scoreRecitation({
  required int surah,
  required Map<int, int> wordsPerAyah,
  required WordRef? furthest,
  required Iterable<Mistake> mistakes,
}) {
  final ayahs = wordsPerAyah.keys.toList()..sort();
  final range = [
    for (final a in ayahs)
      for (var w = 1; w <= wordsPerAyah[a]!; w++) WordRef(surah, a, w),
  ];
  final all = mistakes.toList();
  if (range.isEmpty) {
    return RecitationResult(words: 0, slips: 0, marked: const {}, heardAnything: furthest != null || all.isNotEmpty);
  }

  final last = range.last;
  final secondLast = range.length >= 2 ? range[range.length - 2] : null;
  final reachedEnd = furthest != null && (furthest.compareTo(last) >= 0 || furthest == secondLast);

  final marked = <WordRef>{};
  for (final word in range) {
    final reached = furthest != null && (word.compareTo(furthest) <= 0 || (word == last && reachedEnd));
    if (!reached) {
      marked.add(word);
      continue;
    }
    if (all.any((m) => m.kind != 'added_word' && m.includes(word))) marked.add(word);
  }

  final inRange = range.toSet();
  final extra = all.where((m) => m.kind == 'added_word' && inRange.contains(m.at)).length;

  return RecitationResult(
    words: range.length,
    slips: marked.length + extra,
    marked: marked,
    heardAnything: furthest != null || all.isNotEmpty,
  );
}

/// A lesson's score: each exercise's score in proportion to its weight.
double weightedScore(List<({double score, double weight})> results) {
  var total = 0.0;
  var weights = 0.0;
  for (final r in results) {
    total += r.score.clamp(0.0, 1.0) * r.weight;
    weights += r.weight;
  }
  return weights == 0 ? 0 : total / weights;
}

/// The score a lesson records, given whether its recitation was skipped.
///
/// Reading and understanding are enough to open the next lesson, so a first
/// pass ([level] 0) counts in full either way. Past that, a level means the
/// lesson is held in memory, which only reciting shows: a lesson whose
/// recitation was skipped can hold its level but not move up.
double lessonScore({required double score, required int level, required bool recitationSkipped}) {
  if (!recitationSkipped || level <= 0) return score;
  return score.clamp(0.0, _holdsLevel);
}

/// Just under the share that moves a lesson up (see `Mastery.afterLesson`).
const _holdsLevel = 0.79;

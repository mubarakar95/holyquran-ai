import 'dart:math';

/// One ayah, split into words, with the Malayalam meaning of each word.
///
/// The two lists are the same length; an ayah where they are not is skipped.
/// A meaning may be empty: the word-by-word data folds particles into the
/// meaning of the word beside them, so those words are left out of meaning
/// questions but still count for reading and ordering.
class AyahWords {
  final String verseKey;
  final List<String> arabic;
  final List<String> meanings;

  const AyahWords({required this.verseKey, required this.arabic, required this.meanings});

  bool get isUsable =>
      arabic.length == meanings.length &&
      arabic.length >= 2 &&
      arabic.every((w) => w.trim().isNotEmpty);

  /// Word positions that carry a meaning of their own.
  List<int> get translatedWords =>
      [for (var i = 0; i < meanings.length; i++) if (meanings[i].trim().isNotEmpty) i];
}

sealed class Exercise {
  final String verseKey;
  const Exercise(this.verseKey);

  /// Shown above the exercise.
  String get instruction;
}

/// The ayah with one word taken out, and four Arabic words to choose from.
class ChooseWordExercise extends Exercise {
  final List<String> words;
  final int blankIndex;
  final List<String> options;
  final int answerIndex;

  const ChooseWordExercise({
    required String verseKey,
    required this.words,
    required this.blankIndex,
    required this.options,
    required this.answerIndex,
  }) : super(verseKey);

  @override
  String get instruction => 'Which word is missing?';
}

/// One Arabic word, and four meanings to choose from.
class MatchMeaningExercise extends Exercise {
  final String arabic;
  final List<String> options;
  final int answerIndex;

  const MatchMeaningExercise({
    required String verseKey,
    required this.arabic,
    required this.options,
    required this.answerIndex,
  }) : super(verseKey);

  @override
  String get instruction => 'What does this word mean?';
}

/// The words of an ayah, shuffled, to be tapped back into order.
class OrderWordsExercise extends Exercise {
  final List<String> correct;
  final List<String> shuffled;

  const OrderWordsExercise({
    required String verseKey,
    required this.correct,
    required this.shuffled,
  }) : super(verseKey);

  @override
  String get instruction => 'Put the ayah in order';
}

const _optionCount = 4;

/// Builds a short lesson from the ayahs of one node.
///
/// [pool] supplies wrong answers; pass the surrounding surah so the choices
/// look plausible. The [random] is taken as an argument so a lesson can be
/// rebuilt exactly in a test.
List<Exercise> buildLesson({
  required List<AyahWords> ayahs,
  required List<AyahWords> pool,
  required Random random,
  int count = 6,
}) {
  final usable = [for (final a in ayahs) if (a.isUsable) a];
  if (usable.isEmpty) return const [];

  final wordPool = <String>{};
  final meaningPool = <String>{};
  for (final a in [...pool, ...usable]) {
    if (!a.isUsable) continue;
    wordPool.addAll(a.arabic);
    for (final i in a.translatedWords) {
      meaningPool.add(a.meanings[i]);
    }
  }

  // Keeps the same ayah and word from being asked twice in one lesson.
  final asked = <String>{};
  final exercises = <Exercise>[];
  // Rotate through the ayahs so one short ayah is not asked six times.
  for (var i = 0; exercises.length < count && i < count * 4; i++) {
    final ayah = usable[i % usable.length];
    final made = switch (i % 3) {
      0 => _chooseWord(ayah, wordPool, random, asked),
      1 => _matchMeaning(ayah, meaningPool, random, asked),
      _ => _orderWords(ayah, random, asked),
    };
    if (made != null) exercises.add(made);
  }
  return exercises;
}

/// Picks a word position that has not been asked about yet in this lesson.
int? _freePosition(List<int> candidates, String tag, Set<String> asked, Random random) {
  final free = [for (final i in candidates) if (!asked.contains('$tag:$i')) i];
  if (free.isEmpty) return null;
  final chosen = free[random.nextInt(free.length)];
  asked.add('$tag:$chosen');
  return chosen;
}

ChooseWordExercise? _chooseWord(
    AyahWords ayah, Set<String> pool, Random random, Set<String> asked) {
  final blank = _freePosition(
    [for (var i = 0; i < ayah.arabic.length; i++) i],
    'blank:${ayah.verseKey}',
    asked,
    random,
  );
  if (blank == null) return null;
  final answer = ayah.arabic[blank];
  final options = _optionsAround(answer, pool, random);
  if (options == null) return null;
  return ChooseWordExercise(
    verseKey: ayah.verseKey,
    words: ayah.arabic,
    blankIndex: blank,
    options: options,
    answerIndex: options.indexOf(answer),
  );
}

MatchMeaningExercise? _matchMeaning(
    AyahWords ayah, Set<String> pool, Random random, Set<String> asked) {
  // Only words that carry a meaning of their own can be asked about.
  final index = _freePosition(
    ayah.translatedWords,
    'mean:${ayah.verseKey}',
    asked,
    random,
  );
  if (index == null) return null;
  final answer = ayah.meanings[index];
  final options = _optionsAround(answer, pool, random);
  if (options == null) return null;
  return MatchMeaningExercise(
    verseKey: ayah.verseKey,
    arabic: ayah.arabic[index],
    options: options,
    answerIndex: options.indexOf(answer),
  );
}

OrderWordsExercise? _orderWords(AyahWords ayah, Random random, Set<String> asked) {
  // Two words is not a puzzle, and a long ayah turns into a chore.
  if (ayah.arabic.length < 3 || ayah.arabic.length > 8) return null;
  if (!asked.add('order:${ayah.verseKey}')) return null;
  final shuffled = [...ayah.arabic]..shuffle(random);
  // A shuffle that changed nothing would show the answer already laid out.
  if (_sameOrder(shuffled, ayah.arabic)) {
    final swapped = [...shuffled];
    swapped.add(swapped.removeAt(0));
    return OrderWordsExercise(verseKey: ayah.verseKey, correct: ayah.arabic, shuffled: swapped);
  }
  return OrderWordsExercise(verseKey: ayah.verseKey, correct: ayah.arabic, shuffled: shuffled);
}

bool _sameOrder(List<String> a, List<String> b) {
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// The answer plus distinct wrong answers, shuffled. Null when the pool is
/// too small to make a fair question.
List<String>? _optionsAround(String answer, Set<String> pool, Random random) {
  final others = [for (final w in pool) if (w != answer) w]..shuffle(random);
  if (others.length < _optionCount - 1) return null;
  final options = [answer, ...others.take(_optionCount - 1)]..shuffle(random);
  return options;
}

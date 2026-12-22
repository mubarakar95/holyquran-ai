import 'dart:math';

/// One ayah, split into words, with the meaning of each word.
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
      arabic.length == meanings.length && arabic.length >= 2 && arabic.every((w) => w.trim().isNotEmpty);

  /// Word positions that carry a meaning of their own.
  List<int> get translatedWords => [
        for (var i = 0; i < meanings.length; i++)
          if (meanings[i].trim().isNotEmpty) i
      ];

  int get surah => int.parse(verseKey.split(':')[0]);
  int get ayah => int.parse(verseKey.split(':')[1]);
}

sealed class Exercise {
  final String verseKey;
  const Exercise(this.verseKey);

  /// Shown above the exercise.
  String get instruction;

  /// How much it counts towards the lesson's score.
  double get weight => 1;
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

/// Hear the lesson from a reciter, as often as wanted, before being asked
/// anything. Nothing is scored.
class ListenExercise extends Exercise {
  final List<AyahWords> ayahs;

  ListenExercise(this.ayahs) : super(ayahs.first.verseKey);

  @override
  double get weight => 0;

  @override
  String get instruction => 'Listen, and repeat after the reciter';
}

/// How a recitation exercise shows the text.
enum ReciteMode {
  /// The ayahs are on screen: read them aloud (nazira).
  readAlong,

  /// The ayahs are hidden and appear word by word as they are recited.
  fromMemory,

  /// The ayah before is shown as a cue, and the next one is recited from
  /// memory: the link between ayahs that hifz depends on.
  continueNext,
}

/// Recite one or more ayahs aloud, checked word by word by the on-device
/// recitation checker.
class ReciteExercise extends Exercise {
  /// The ayahs to recite, in order and without gaps.
  final List<AyahWords> ayahs;
  final ReciteMode mode;

  /// The ayah shown before the hidden one, for [ReciteMode.continueNext].
  final AyahWords? cue;

  /// The end-of-lesson test of the whole lesson. Counts double.
  final bool checkpoint;

  ReciteExercise({
    required this.ayahs,
    required this.mode,
    this.cue,
    this.checkpoint = false,
  }) : super(ayahs.first.verseKey);

  int get surah => ayahs.first.surah;
  int get fromAyah => ayahs.first.ayah;
  int get toAyah => ayahs.last.ayah;

  Map<int, int> get wordsPerAyah => {for (final a in ayahs) a.ayah: a.arabic.length};

  @override
  double get weight => checkpoint ? 2 : 1;

  @override
  String get instruction => switch (mode) {
        ReciteMode.readAlong => checkpoint ? 'Read the lesson aloud' : 'Read this aloud',
        ReciteMode.fromMemory => checkpoint ? 'Recite the lesson from memory' : 'Recite it from memory',
        ReciteMode.continueNext => 'What comes next? Recite it',
      };
}

const _optionCount = 4;

/// Builds a short lesson from the ayahs of one node.
///
/// [pool] supplies wrong answers; pass the surrounding surah so the choices
/// look plausible. The [random] is taken as an argument so a lesson can be
/// rebuilt exactly in a test.
///
/// With [recitation] on, the lesson ends in reciting, following the usual
/// order of hifz: the first time through ([level] 0) the lesson is read aloud
/// with the text on screen; after that, one ayah is recited from the one
/// before it and the whole lesson from memory.
List<Exercise> buildLesson({
  required List<AyahWords> ayahs,
  required List<AyahWords> pool,
  required Random random,
  int count = 6,
  int level = 0,
  bool recitation = false,
  bool listen = false,
}) {
  final usable = [
    for (final a in ayahs)
      if (a.isUsable) a
  ];
  if (usable.isEmpty) return const [];
  // New ayahs are heard before anything is asked about them.
  if (listen && level <= 0) {
    final rest = buildLesson(
      ayahs: ayahs,
      pool: pool,
      random: random,
      count: count,
      level: level,
      recitation: recitation,
    );
    return rest.isEmpty ? rest : [ListenExercise(usable), ...rest];
  }

  if (!recitation || !_inOneRun(usable)) {
    return _textExercises(usable, pool, random, count);
  }
  final learning = level <= 0;
  final text = _textExercises(usable, pool, random, count - (learning ? 1 : 2));
  if (text.isEmpty) return const [];

  ReciteExercise? link;
  if (!learning && usable.length >= 2) {
    final i = 1 + random.nextInt(usable.length - 1);
    link = ReciteExercise(ayahs: [usable[i]], cue: usable[i - 1], mode: ReciteMode.continueNext);
  }
  return [
    ...text,
    if (link != null) link,
    ReciteExercise(
      ayahs: usable,
      mode: learning ? ReciteMode.readAlong : ReciteMode.fromMemory,
      checkpoint: true,
    ),
  ];
}

/// The checker takes one unbroken run of ayahs from one surah.
bool _inOneRun(List<AyahWords> ayahs) {
  for (var i = 1; i < ayahs.length; i++) {
    if (ayahs[i].surah != ayahs[0].surah || ayahs[i].ayah != ayahs[i - 1].ayah + 1) return false;
  }
  return true;
}

List<Exercise> _textExercises(
  List<AyahWords> usable,
  List<AyahWords> pool,
  Random random,
  int count,
) {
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
  final free = [
    for (final i in candidates)
      if (!asked.contains('$tag:$i')) i
  ];
  if (free.isEmpty) return null;
  final chosen = free[random.nextInt(free.length)];
  asked.add('$tag:$chosen');
  return chosen;
}

ChooseWordExercise? _chooseWord(AyahWords ayah, Set<String> pool, Random random, Set<String> asked) {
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

MatchMeaningExercise? _matchMeaning(AyahWords ayah, Set<String> pool, Random random, Set<String> asked) {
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
  final others = [
    for (final w in pool)
      if (w != answer) w
  ]..shuffle(random);
  if (others.length < _optionCount - 1) return null;
  final options = [answer, ...others.take(_optionCount - 1)]..shuffle(random);
  return options;
}

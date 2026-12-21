/// One word of the mushaf, numbered as the page data numbers it (from 1).
class WordRef implements Comparable<WordRef> {
  final int surah;
  final int ayah;
  final int word;

  const WordRef(this.surah, this.ayah, this.word);

  /// From the checker, which splits one word of 15:7 that the page keeps whole.
  static WordRef? fromChecker(Object? json) {
    if (json is! Map) return null;
    final surah = (json['surah'] as num?)?.toInt();
    final ayah = (json['ayah'] as num?)?.toInt();
    var word = (json['word'] as num?)?.toInt();
    if (surah == null || ayah == null || word == null) return null;
    if (surah == 15 && ayah == 7 && word >= 2) word -= 1;
    return WordRef(surah, ayah, word);
  }

  String get verseKey => '$surah:$ayah';

  @override
  int compareTo(WordRef other) {
    if (surah != other.surah) return surah - other.surah;
    if (ayah != other.ayah) return ayah - other.ayah;
    return word - other.word;
  }

  @override
  bool operator ==(Object other) => other is WordRef && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(surah, ayah, word);

  @override
  String toString() => '$surah:$ayah:$word';
}

class Mistake {
  final String id;
  final String kind;
  final WordRef at;

  /// The last word concerned; more than [at] when several were passed over.
  final WordRef to;

  const Mistake({required this.id, required this.kind, required this.at, WordRef? to}) : to = to ?? at;

  bool includes(WordRef word) => word.compareTo(at) >= 0 && word.compareTo(to) <= 0;

  /// Where it is within the surah, for the review list.
  String get where {
    if (at == to) return 'ayah ${at.ayah}, word ${at.word}';
    if (at.ayah == to.ayah) return 'ayah ${at.ayah}, words ${at.word} to ${to.word}';
    return 'ayah ${at.ayah}, word ${at.word} to ayah ${to.ayah}, word ${to.word}';
  }

  String get label => switch (kind) {
        'wrong_word' => 'Different word',
        'omitted_word' => 'Word left out',
        'added_word' => 'Extra word',
        'skipped_passage' => 'Passage skipped',
        _ => 'Check this word',
      };
}

enum ReciteStatus { off, loading, listening, finishing, done, failed }

/// Who started a take. There is one checker, shared by the Mushaf reader and
/// Journey lessons; each only follows its own takes.
enum ReciteSource { reader, journey }

/// The tajweed model's part in a take: it runs only when downloaded and
/// switched on, and reports after the word checker, once the take ends.
enum TajweedStatus { off, listening, checking, done, failed }

class RecitationState {
  final ReciteStatus status;
  final String? error;

  /// First ayah of the take.
  final WordRef? from;

  /// The word last heard.
  final WordRef? current;

  /// The furthest word reached; everything from [from] to here has been recited.
  final WordRef? furthest;
  final Map<String, Mistake> mistakes;

  /// Hides words until they are recited, for memorisation.
  final bool hideText;

  final ReciteSource source;

  /// Last ayah of the take.
  final int? toAyah;
  final TajweedStatus tajweed;

  /// What the tajweed model heard, in quran-transcript's phonetic letters.
  final String? heardSounds;

  const RecitationState({
    this.status = ReciteStatus.off,
    this.error,
    this.from,
    this.current,
    this.furthest,
    this.mistakes = const {},
    this.hideText = false,
    this.source = ReciteSource.reader,
    this.toAyah,
    this.tajweed = TajweedStatus.off,
    this.heardSounds,
  });

  bool get active =>
      status == ReciteStatus.loading || status == ReciteStatus.listening || status == ReciteStatus.finishing;

  /// Whether the page should show recitation marks.
  bool get marking => status != ReciteStatus.off && status != ReciteStatus.failed;

  bool recited(WordRef word) =>
      from != null &&
      furthest != null &&
      word.surah == from!.surah &&
      word.compareTo(from!) >= 0 &&
      word.compareTo(furthest!) <= 0;

  /// True for words this take is about, heard or not.
  bool covers(WordRef word) => from != null && word.surah == from!.surah && word.compareTo(from!) >= 0;

  RecitationState copyWith({
    ReciteStatus? status,
    String? error,
    WordRef? from,
    WordRef? current,
    WordRef? furthest,
    Map<String, Mistake>? mistakes,
    bool? hideText,
    ReciteSource? source,
    int? toAyah,
    TajweedStatus? tajweed,
    String? heardSounds,
  }) {
    return RecitationState(
      status: status ?? this.status,
      error: error ?? this.error,
      from: from ?? this.from,
      current: current ?? this.current,
      furthest: furthest ?? this.furthest,
      mistakes: mistakes ?? this.mistakes,
      hideText: hideText ?? this.hideText,
      source: source ?? this.source,
      toAyah: toAyah ?? this.toAyah,
      tajweed: tajweed ?? this.tajweed,
      heardSounds: heardSounds ?? this.heardSounds,
    );
  }

  /// The state after one message from the checker.
  RecitationState apply(Map<String, dynamic> message) {
    switch (message['type']) {
      case 'listening':
        return status == ReciteStatus.loading ? copyWith(status: ReciteStatus.listening) : this;
      case 'position':
        final heard = WordRef.fromChecker(message['heard']);
        // A place outside the take, or one the checker isn't sure of, is not marked.
        if (!active || heard == null || message['state'] != 'locked' || !covers(heard)) return this;
        final reached = furthest == null || heard.compareTo(furthest!) > 0 ? heard : furthest;
        return copyWith(current: heard, furthest: reached);
      case 'mistake':
        final at = WordRef.fromChecker(message['location']);
        final id = message['id']?.toString();
        if (!active || at == null || id == null) return this;
        final next = Map<String, Mistake>.of(mistakes);
        final state = message['state'];
        if (state == 'resolved' || state == 'uncertain') {
          next.remove(id);
        } else {
          next[id] = Mistake(
              id: id, kind: message['kind']?.toString() ?? '', at: at, to: WordRef.fromChecker(message['end']));
        }
        return copyWith(mistakes: next);
      case 'done':
        // The checker's final list replaces what was shown along the way.
        final finals = <String, Mistake>{};
        for (final item in (message['mistakes'] as List? ?? const [])) {
          final at = WordRef.fromChecker(item['location']);
          if (at == null) continue;
          final id = item['id'].toString();
          finals[id] =
              Mistake(id: id, kind: item['kind'].toString(), at: at, to: WordRef.fromChecker(item['end']));
        }
        return copyWith(
          status: ReciteStatus.done,
          mistakes: finals,
          tajweed: tajweed == TajweedStatus.listening ? TajweedStatus.checking : tajweed,
        );
      case 'tajweed':
        if (tajweed == TajweedStatus.off) return this;
        final heard = message['heard'];
        return heard is String
            ? copyWith(tajweed: TajweedStatus.done, heardSounds: heard)
            : copyWith(tajweed: TajweedStatus.failed);
      case 'error':
        return copyWith(status: ReciteStatus.failed, error: message['message']?.toString());
    }
    return this;
  }
}

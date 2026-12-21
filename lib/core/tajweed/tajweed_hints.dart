import 'tajweed_check.dart';

/// One thing to show the reciter: where, which rule, and what was heard.
class TajweedHint {
  final String ayah;

  /// Word of the ayah, counted from 0.
  final int word;
  final String title;
  final String detail;
  final TajweedRule? rule;

  const TajweedHint({required this.ayah, required this.word, required this.title, required this.detail, this.rule});

  int get surahNumber => int.parse(ayah.split(':')[0]);
  int get ayahNumber => int.parse(ayah.split(':')[1]);
}

const _vowelNames = {'َ': 'fatha', 'ُ': 'damma', 'ِ': 'kasra'};

String _vowel(String group) => _vowelNames[group.isEmpty ? '' : group[group.length - 1]] ?? 'no vowel';

String _counts(num n) {
  final rounded = (n * 2).round() / 2;
  final text = rounded == rounded.roundToDouble() ? rounded.toInt().toString() : rounded.toString();
  return rounded == 1 ? '$text count' : '$text counts';
}

/// The tajweed hints for one take: what the model heard in [heard], against
/// ayahs [from] to [to] of [surah].
///
/// Only rules and vowels are reported. Wrong or missing words are the word
/// checker's to report, so places it already marked are left out
/// ([skipWords], as `"surah:ayah"` to 0-based word indexes), and so is
/// anything after [reachedAyah]:[reachedWord] (0-based), which wasn't recited.
List<TajweedHint> tajweedHints({
  required TajweedReference reference,
  required int surah,
  required int from,
  required int to,
  required String heard,
  int? reachedAyah,
  int? reachedWord,
  Map<String, Set<int>> skipWords = const {},
}) {
  var groups = reference.range(surah, from, to);
  if (reachedAyah != null) {
    groups = [
      for (final g in groups)
        if (_before(g, surah, reachedAyah, reachedWord)) g,
    ];
  }
  if (groups.isEmpty || heard.isEmpty) return const [];

  final hints = <TajweedHint>[];
  final seen = <String>{};
  for (final issue in reference.explain(groups, heard)) {
    final at = issue.at;
    if (at == null || issue.op == IssueOp.insert && issue.kind != IssueKind.vowel) continue;
    if (skipWords[at.ayah]?.contains(at.word) ?? false) continue;

    TajweedHint? hint;
    if (issue.kind == IssueKind.vowel) {
      hint = TajweedHint(
        ayah: at.ayah,
        word: at.word,
        title: 'Vowel',
        detail: 'Should be ${_vowel(issue.expected)}, heard ${_vowel(issue.heard)}',
      );
    } else if (issue.kind == IssueKind.tajweed) {
      final rules = issue.checkedRules;
      if (rules.isEmpty) continue;
      final rule = rules.first;
      final String detail;
      if (issue.expectedLength >= 0 && issue.heardLength >= 0) {
        final short = issue.heardLength < issue.expectedLength;
        detail = '${short ? 'Too short' : 'Too long'}: about ${_counts(issue.heardLength)}, '
            'should be ${_counts(issue.expectedLength)}';
      } else if (issue.op == IssueOp.delete) {
        detail = 'Not heard';
      } else {
        detail = 'Not applied as it should be';
      }
      hint = TajweedHint(ayah: at.ayah, word: at.word, title: rule.english, detail: detail, rule: rule);
    }
    if (hint == null) continue;
    if (seen.add('${hint.ayah}/${hint.word}/${hint.title}')) hints.add(hint);
  }
  return hints;
}

bool _before(SoundGroup g, int surah, int ayah, int? word) {
  final number = int.parse(g.ayah.split(':')[1]);
  if (number != ayah) return number < ayah;
  return word == null || g.word <= word;
}

/// Compares what the Quran Muaalem model heard with how the ayahs should
/// sound, and names the tajweed rule behind each difference.
///
/// This is a Dart port of the general comparison in quran-transcript's
/// `explain_error` (MIT, by obadx), without its extra patterns for noon and
/// meem. The expected sounds come from `assets/data/tajweed-reference.json`,
/// built by `tool/tajweed/build_reference.py`; test/tajweed_test.dart checks
/// this port against the Python original.
library;

import 'dart:convert';

/// How a rule is checked. `count` rules compare lengths, `match` rules need
/// the exact sound, and `descriptive` rules are named but never marked.
enum RuleKind { madd, leen, ghonna, merge, match, descriptive }

class TajweedRule {
  /// The rule's name in quran-transcript, e.g. `NORMAL_MADD`.
  final String type;
  final String english;
  final String arabic;
  final RuleKind kind;

  const TajweedRule({required this.type, required this.english, required this.arabic, required this.kind});

  bool get countsLength => kind != RuleKind.match && kind != RuleKind.descriptive;
}

/// A rule as it applies at one place: [golden] is the length it calls for, in
/// harakat, or -1 when length does not apply.
typedef AppliedRule = ({TajweedRule rule, int golden});

/// One group of sounds the comparison works on: a letter with its vowel, or a
/// run of one lengthened sound.
class SoundGroup {
  final String text;
  final String ayah;

  /// The word of the ayah it belongs to, counted from 0.
  final int word;
  final List<AppliedRule> rules;

  const SoundGroup({required this.text, required this.ayah, required this.word, required this.rules});
}

enum IssueKind {
  /// A tajweed rule was not applied: a madd too short, a missing ghunna or qalqala.
  tajweed,

  /// The wrong vowel, or a vowel where there should be none.
  vowel,

  /// A sound said wrongly, left out, or added.
  sound,
}

enum IssueOp { replace, delete, insert }

class TajweedIssue {
  final IssueKind kind;
  final IssueOp op;

  /// The expected group it concerns; null for a sound added after the end.
  final SoundGroup? at;

  /// Where in the expected sounds, as character offsets [start, end).
  final int start;
  final int end;
  final String expected;
  final String heard;

  /// For length rules: the length called for and the length heard, in harakat; else -1.
  final num expectedLength;
  final num heardLength;
  final List<TajweedRule> rules;

  const TajweedIssue({
    required this.kind,
    required this.op,
    required this.at,
    required this.start,
    required this.end,
    required this.expected,
    required this.heard,
    this.expectedLength = -1,
    this.heardLength = -1,
    this.rules = const [],
  });

  /// The rules worth showing: those that can actually be got wrong.
  List<TajweedRule> get checkedRules => [for (final r in rules) if (r.kind != RuleKind.descriptive) r];
}

class _Ayah {
  final int words;
  final String phonemes;
  final List<SoundGroup> groups;
  const _Ayah(this.words, this.phonemes, this.groups);
}

class TajweedReference {
  final String core;
  final String residuals;
  final String harakat;
  final List<TajweedRule> rules;
  final Map<String, _Ayah> _ayahs;
  final RegExp _chunker;

  TajweedReference._(this.core, this.residuals, this.harakat, this.rules, this._ayahs)
      : _chunker = RegExp(
          '((?:${core.split('').map((c) => '${RegExp.escape(c)}+').join('|')})'
          '[${residuals.split('').map(RegExp.escape).join()}]?)',
        );

  factory TajweedReference.fromJson(Map<String, dynamic> json) {
    final alphabet = json['alphabet'] as Map<String, dynamic>;
    final rules = [
      for (final r in json['rules'] as List)
        TajweedRule(
          type: r['type'] as String,
          english: r['en'] as String,
          arabic: r['ar'] as String,
          kind: RuleKind.values.byName(r['kind'] as String),
        ),
    ];
    final ayahs = <String, _Ayah>{};
    for (final entry in (json['ayahs'] as Map<String, dynamic>).entries) {
      final a = entry.value as Map<String, dynamic>;
      final phonemes = a['ph'] as String;
      final groups = <SoundGroup>[];
      var start = 0;
      for (final row in a['g'] as List) {
        final length = row[0] as int;
        groups.add(SoundGroup(
          text: phonemes.substring(start, start + length),
          ayah: entry.key,
          word: row[1] as int,
          rules: [
            for (final applied in row[2] as List) (rule: rules[applied[0] as int], golden: applied[1] as int),
          ],
        ));
        start += length;
      }
      ayahs[entry.key] = _Ayah(a['words'] as int, phonemes, groups);
    }
    return TajweedReference._(
      alphabet['core'] as String,
      alphabet['residuals'] as String,
      alphabet['harakat'] as String,
      rules,
      ayahs,
    );
  }

  factory TajweedReference.parse(String source) =>
      TajweedReference.fromJson(jsonDecode(source) as Map<String, dynamic>);

  bool has(String ayah) => _ayahs.containsKey(ayah);

  /// The number of words quran-transcript counts in [ayah]. A few ayahs split
  /// words differently from the app's text; check before trusting [SoundGroup.word].
  int wordsIn(String ayah) => _ayahs[ayah]?.words ?? 0;

  /// The expected sounds of ayahs [from] to [to] of [surah], recited with a
  /// stop at the end of each.
  List<SoundGroup> range(int surah, int from, int to) => [
        for (var a = from; a <= to; a++) ...?_ayahs['$surah:$a']?.groups,
      ];

  /// Splits sounds into groups the way quran-transcript does.
  List<String> chunk(String phonemes) => [for (final m in _chunker.allMatches(phonemes)) m.group(0)!];

  /// What differs between [expected] and the [heard] sounds.
  List<TajweedIssue> explain(List<SoundGroup> expected, String heard) {
    final pred = chunk(heard);
    final issues = <TajweedIssue>[];
    var refStart = 0;
    var refEnd = 0;

    for (final step in _align([for (final g in expected) g.text[0]], [for (final g in pred) g[0]])) {
      final group = step.ref < expected.length ? expected[step.ref] : null;
      final ref = group?.text ?? '';
      final said = step.pred < pred.length ? pred[step.pred] : '';
      if (step.op != _Op.insert) refEnd = refStart + ref.length;
      final start = refStart;
      final end = step.op == _Op.insert ? refStart : refEnd;
      final rules = group?.rules ?? const <AppliedRule>[];

      TajweedIssue issue(IssueKind kind, IssueOp op, {num expectedLength = -1, num heardLength = -1, List<AppliedRule>? about}) =>
          TajweedIssue(
            kind: kind,
            op: op,
            at: group,
            start: start,
            end: end,
            expected: op == IssueOp.insert ? '' : ref,
            heard: said,
            expectedLength: expectedLength,
            heardLength: heardLength,
            rules: [for (final r in about ?? const <AppliedRule>[]) r.rule],
          );

      switch (step.op) {
        case _Op.insert:
          issues.add(issue(IssueKind.sound, IssueOp.insert));
        case _Op.replace:
          issues.add(rules.isNotEmpty
              ? issue(IssueKind.tajweed, IssueOp.replace, about: rules)
              : issue(IssueKind.sound, IssueOp.replace));
        case _Op.delete:
          issues.add(TajweedIssue(
            kind: rules.isNotEmpty ? IssueKind.tajweed : IssueKind.sound,
            op: IssueOp.delete,
            at: group,
            start: start,
            end: end,
            expected: ref,
            heard: '',
            rules: [for (final r in rules) r.rule],
          ));
        case _Op.equal:
          if (ref == said) break;
          final vowelWrong = harakat.contains(ref[ref.length - 1]) && said[said.length - 1] != ref[ref.length - 1];
          if (rules.isNotEmpty) {
            final descriptive = [for (final r in rules) if (r.rule.kind == RuleKind.descriptive) r];
            for (final applied in rules) {
              var expectedLength = -1 as num;
              var heardLength = -1 as num;
              var wrong = false;
              if (applied.rule.countsLength) {
                heardLength = _count(applied.rule.kind, ref, said);
                expectedLength = applied.golden;
                wrong = heardLength != expectedLength;
              } else if (applied.rule.kind == RuleKind.match) {
                wrong = ref != said;
              }
              if (wrong) {
                issues.add(issue(IssueKind.tajweed, IssueOp.replace,
                    expectedLength: expectedLength, heardLength: heardLength, about: [applied, ...descriptive]));
              }
              // quran-transcript reports the vowel once per rule here; kept for parity.
              if (vowelWrong) issues.add(_vowelIssue(group!, ref, said, start, end, descriptive));
            }
          } else if (vowelWrong ||
              (harakat.contains(said[said.length - 1]) && !harakat.contains(ref[ref.length - 1]))) {
            issues.add(_vowelIssue(group!, ref, said, start, end, const []));
          } else if (residuals.contains(ref[ref.length - 1])) {
            // Imala, sakt and the like: not checked yet, as in quran-transcript.
          } else {
            issues.add(issue(IssueKind.sound, IssueOp.replace));
          }
      }
      refStart = refEnd;
    }
    return issues;
  }

  TajweedIssue _vowelIssue(SoundGroup group, String ref, String said, int start, int end, List<AppliedRule> rules) =>
      TajweedIssue(
        kind: IssueKind.vowel,
        op: said.length > ref.length
            ? IssueOp.insert
            : said.length < ref.length
                ? IssueOp.delete
                : IssueOp.replace,
        at: group,
        start: start,
        end: end,
        expected: ref,
        heard: said,
        rules: [for (final r in rules) r.rule],
      );

  num _count(RuleKind kind, String ref, String said) {
    switch (kind) {
      case RuleKind.madd:
        return said.length;
      case RuleKind.leen:
        return said.length + 1;
      case RuleKind.ghonna:
        final length = said[said.length - 1] != said[0] ? said.length - 1 : said.length;
        return const {'ي', 'و', 'ں', '۾'}.contains(ref[0]) ? (length + 1) / 2 : length / 2;
      case RuleKind.merge:
        var length = 1;
        for (final c in said.substring(1).split('')) {
          if (!residuals.contains(c)) length++;
        }
        return length;
      case RuleKind.match:
      case RuleKind.descriptive:
        return 0;
    }
  }
}

enum _Op { equal, replace, insert, delete }

typedef _Step = ({_Op op, int ref, int pred});

/// Levenshtein alignment of two sequences, one step per item, in the order
/// python-Levenshtein's `opcodes` gives.
List<_Step> _align(List<String> a, List<String> b) {
  final n = a.length;
  final m = b.length;
  final d = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = 0; i <= n; i++) {
    d[i][0] = i;
  }
  for (var j = 0; j <= m; j++) {
    d[0][j] = j;
  }
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      final best = d[i - 1][j - 1] + cost;
      final del = d[i - 1][j] + 1;
      final ins = d[i][j - 1] + 1;
      d[i][j] = best < del ? (best < ins ? best : ins) : (del < ins ? del : ins);
    }
  }
  final steps = <_Step>[];
  var i = n;
  var j = m;
  // Walking back from the end, python-Levenshtein takes a deletion, then an
  // insertion, before a match or substitution when they cost the same.
  while (i > 0 || j > 0) {
    if (i > 0 && d[i][j] == d[i - 1][j] + 1) {
      steps.add((op: _Op.delete, ref: i - 1, pred: j));
      i--;
    } else if (j > 0 && d[i][j] == d[i][j - 1] + 1) {
      steps.add((op: _Op.insert, ref: i, pred: j - 1));
      j--;
    } else {
      steps.add((op: a[i - 1] == b[j - 1] ? _Op.equal : _Op.replace, ref: i - 1, pred: j - 1));
      i--;
      j--;
    }
  }
  return steps.reversed.toList();
}

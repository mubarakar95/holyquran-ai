import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_easy_native/core/models/recitation.dart';
import 'package:quran_easy_native/core/tajweed/ai_notice.dart';
import 'package:quran_easy_native/core/tajweed/tajweed_check.dart';
import 'package:quran_easy_native/core/tajweed/tajweed_hints.dart';

void main() {
  final reference = TajweedReference.parse(File('assets/data/tajweed-reference.json').readAsStringSync());
  final cases = jsonDecode(File('test/fixtures/tajweed_cases.json').readAsStringSync()) as List;

  Map<String, Object?> asJson(TajweedIssue e) => {
        'type': switch (e.kind) {
          IssueKind.tajweed => 'tajweed',
          IssueKind.vowel => 'tashkeel',
          IssueKind.sound => 'normal',
        },
        'op': e.op.name,
        'ph': [e.start, e.end],
        'expected': e.expected,
        'heard': e.heard,
        'expectedLen': e.expectedLength,
        'heardLen': e.heardLength,
        'rules': [for (final r in e.rules) r.type],
      };

  test('a correct recitation has no issues', () {
    for (final key in ['1:1', '112:1', '113:4', '114:1']) {
      final parts = key.split(':').map(int.parse).toList();
      final groups = reference.range(parts[0], parts[1], parts[1]);
      expect(reference.explain(groups, groups.map((g) => g.text).join()), isEmpty, reason: key);
    }
  });

  test('says the same as quran-transcript about ${cases.length} made-up slips', () {
    final mismatches = <String>[];
    for (final c in cases) {
      final parts = (c['ayah'] as String).split(':').map(int.parse).toList();
      final got = [for (final e in reference.explain(reference.range(parts[0], parts[1], parts[1]), c['heard'] as String)) asJson(e)];
      if (jsonEncode(got) != jsonEncode(c['errors'])) {
        mismatches.add('${c['ayah']} ${c['heard']}\n  want ${jsonEncode(c['errors'])}\n  got  ${jsonEncode(got)}');
      }
    }
    expect(mismatches, isEmpty, reason: '${mismatches.length} differ:\n${mismatches.take(5).join('\n')}');
  });

  test('a madd held too short names the rule and both lengths', () {
    final groups = reference.range(114, 1, 1);
    final heard = groups.map((g) => g.text).join().replaceFirst('اااا', 'اا');
    final issue = reference.explain(groups, heard).single;
    expect(issue.kind, IssueKind.tajweed);
    expect(issue.rules.map((r) => r.english), contains('Aared Madd'));
    expect(issue.expectedLength, 4);
    expect(issue.heardLength, 2);
    expect(issue.at!.word, 3);
  });

  test('a range strings ayahs together with their words', () {
    final groups = reference.range(112, 1, 2);
    expect(groups.first.ayah, '112:1');
    expect(groups.last.ayah, '112:2');
    expect(groups.last.word, reference.wordsIn('112:2') - 1);
  });

  group('hints', () {
    String said(int surah, int from, int to) => reference.range(surah, from, to).map((g) => g.text).join();

    test('a clean take gives none', () {
      expect(tajweedHints(reference: reference, surah: 112, from: 1, to: 4, heard: said(112, 1, 4)), isEmpty);
    });

    test('a short madd and a missing qalqala are named, once each', () {
      final heard = said(112, 1, 1).replaceFirst('اا', 'ا').replaceFirst('ڇ', '');
      final hints = tajweedHints(reference: reference, surah: 112, from: 1, to: 1, heard: heard);
      expect(hints.map((h) => h.title), ['Normal Madd', 'Qalqalah']);
      expect(hints.first.detail, 'Too short: about 1 count, should be 2 counts');
      expect(hints.first.word, 2);
      expect(hints.last.word, 3);
    });

    test('words the word checker marked are left to it', () {
      final heard = said(112, 1, 1).replaceFirst('ڇ', '');
      final hints = tajweedHints(reference: reference, surah: 112, from: 1, to: 1, heard: heard, skipWords: {
        '112:1': {3},
      });
      expect(hints, isEmpty);
    });

    test('words after where the reciter stopped are not hinted', () {
      final heard = said(112, 1, 1);
      final hints = tajweedHints(reference: reference, surah: 112, from: 1, to: 2, heard: heard, reachedAyah: 1, reachedWord: 3);
      expect(hints, isEmpty);
    });

    test('a wrong vowel says which', () {
      final heard = said(114, 1, 1).replaceFirst('قُ', 'قَ');
      final hint = tajweedHints(reference: reference, surah: 114, from: 1, to: 1, heard: heard).single;
      expect(hint.title, 'Vowel');
      expect(hint.detail, 'Should be damma, heard fatha');
    });
  });

  group('AI notice', () {
    final all = parseNotice(File('assets/tajweed/NOTICE').readAsStringSync());

    test('has the licensor\'s 22 languages and this app\'s Malayalam', () {
      expect(all.where((n) => n.official), hasLength(22));
      expect(all.last.code, 'ml');
      expect(all.firstWhere((n) => n.code == 'en').text, startsWith('This Quranic Teacher is an artificial-intelligence model'));
      expect(all.firstWhere((n) => n.code == 'ar').rightToLeft, isTrue);
    });

    test('always shows Arabic, and the phone\'s language first', () {
      expect(noticesFor(all, ['fr', 'ml']).map((n) => n.code), ['fr', 'ml', 'en', 'ar']);
      expect(noticesFor(all, ['xx', 'xx']).map((n) => n.code), ['en', 'ar']);
      expect(noticesFor(all, ['ar', 'ar']).map((n) => n.code), ['ar', 'en']);
    });
  });

  group('take', () {
    const listening = RecitationState(status: ReciteStatus.finishing, tajweed: TajweedStatus.listening);

    test('waits for tajweed after the words are done', () {
      final done = listening.apply({'type': 'done', 'mistakes': []});
      expect(done.status, ReciteStatus.done);
      expect(done.tajweed, TajweedStatus.checking);
      final heard = done.apply({'type': 'tajweed', 'heard': 'قُل'});
      expect(heard.tajweed, TajweedStatus.done);
      expect(heard.heardSounds, 'قُل');
    });

    test('a tajweed error is not a failed take', () {
      final failed = listening.apply({'type': 'tajweed', 'error': 'no model'});
      expect(failed.tajweed, TajweedStatus.failed);
      expect(failed.status, ReciteStatus.finishing);
    });

    test('ignores tajweed when it was not asked for', () {
      const off = RecitationState(status: ReciteStatus.done);
      expect(off.apply({'type': 'tajweed', 'heard': 'x'}).tajweed, TajweedStatus.off);
    });
  });
}

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_easy_native/core/journey/curriculum.dart';
import 'package:quran_easy_native/core/journey/exercises.dart';
import 'package:quran_easy_native/core/journey/review.dart';

final _now = DateTime(2026, 12, 21, 9);

AyahWords _ayah(String key, int words) => AyahWords(
      verseKey: key,
      arabic: [for (var i = 0; i < words; i++) '$key-ar$i'],
      meanings: [for (var i = 0; i < words; i++) '$key-ml$i'],
    );

void main() {
  group('Mastery', () {
    test('a good lesson moves up a level and waits longer each time', () {
      var held = const Mastery();
      final first = held.afterLesson(1.0, _now);
      expect(first.level, 1);
      expect(first.attempts, 1);
      expect(first.due!.isAfter(_now), isTrue);

      held = first.afterLesson(1.0, _now);
      expect(held.level, 2);
      // Level 2 waits longer than level 1.
      expect(held.due!.difference(_now), greaterThan(first.due!.difference(_now)));
    });

    test('a middling lesson holds the level, a poor one drops it', () {
      final two = const Mastery().afterLesson(1.0, _now).afterLesson(1.0, _now);
      expect(two.level, 2);
      expect(two.afterLesson(0.6, _now).level, 2);
      expect(two.afterLesson(0.2, _now).level, 1);
    });

    test('a failed first lesson never goes below zero and comes straight back', () {
      final failed = const Mastery().afterLesson(0.0, _now);
      expect(failed.level, 0);
      expect(failed.due, isNull);
      expect(failed.isDue(_now), isTrue);
      expect(failed.isNew, isFalse, reason: 'it was attempted, so it is not new');
    });

    test('ease stays inside its bounds', () {
      var held = const Mastery();
      for (var i = 0; i < 40; i++) {
        held = held.afterLesson(1.0, _now);
      }
      expect(held.ease, lessThanOrEqualTo(2.8));
      expect(held.level, Mastery.maxLevel);
      expect(held.isMastered, isTrue);

      for (var i = 0; i < 40; i++) {
        held = held.afterLesson(0.0, _now);
      }
      expect(held.ease, greaterThanOrEqualTo(1.3));
      expect(held.level, 0);
    });

    test('survives a round trip through json', () {
      final held = const Mastery().afterLesson(0.9, _now);
      final back = Mastery.fromJson(held.toJson());
      expect(back.level, held.level);
      expect(back.attempts, held.attempts);
      expect(back.ease, closeTo(held.ease, 1e-9));
      expect(back.due!.difference(held.due!).inSeconds, 0);
    });

    test('unreadable json falls back to a fresh record', () {
      final back = Mastery.fromJson(const {});
      expect(back.level, 0);
      expect(back.isNew, isTrue);
    });
  });

  group('node states', () {
    final ids = ['a', 'b', 'c'];

    test('only the first unseen node is open', () {
      final states = nodeStates(orderedNodeIds: ids, mastery: const {}, now: _now);
      expect(states['a'], NodeState.open);
      expect(states['b'], NodeState.locked);
      expect(states['c'], NodeState.locked);
    });

    test('passing one node opens the next', () {
      final states = nodeStates(
        orderedNodeIds: ids,
        mastery: {'a': const Mastery().afterLesson(1.0, _now)},
        now: _now,
      );
      expect(states['a'], NodeState.resting);
      expect(states['b'], NodeState.open);
      expect(states['c'], NodeState.locked);
    });

    test('a failed node stays reachable but does not open the next one', () {
      final states = nodeStates(
        orderedNodeIds: ids,
        mastery: {'a': const Mastery().afterLesson(0.1, _now)},
        now: _now,
      );
      expect(states['a'], NodeState.due, reason: 'it should come straight back');
      expect(states['b'], NodeState.locked);
    });

    test('a rested node becomes due once its time passes', () {
      final mastery = {'a': const Mastery().afterLesson(1.0, _now)};
      expect(
        nodeStates(orderedNodeIds: ids, mastery: mastery, now: _now)['a'],
        NodeState.resting,
      );
      expect(
        nodeStates(
          orderedNodeIds: ids,
          mastery: mastery,
          now: _now.add(const Duration(days: 30)),
        )['a'],
        NodeState.due,
      );
    });
  });

  group('review list', () {
    test('is longest overdue first, and leaves out nodes never seen', () {
      final mastery = {
        'a': Mastery(level: 2, due: _now.subtract(const Duration(days: 1)), attempts: 2),
        'b': Mastery(level: 2, due: _now.subtract(const Duration(days: 9)), attempts: 2),
        'c': Mastery(level: 2, due: _now.add(const Duration(days: 4)), attempts: 2),
        'd': const Mastery(),
      };
      final due = dueForReview(
        orderedNodeIds: const ['a', 'b', 'c', 'd'],
        mastery: mastery,
        now: _now,
      );
      expect(due, ['b', 'a']);
    });

    test('respects the limit', () {
      final mastery = {
        for (var i = 0; i < 20; i++)
          '$i': Mastery(level: 1, due: _now.subtract(Duration(days: i + 1)), attempts: 1),
      };
      final due = dueForReview(
        orderedNodeIds: [for (var i = 0; i < 20; i++) '$i'],
        mastery: mastery,
        now: _now,
        limit: 3,
      );
      expect(due.length, 3);
      expect(due.first, '19', reason: 'the most overdue comes first');
    });
  });

  group('curriculum', () {
    final stages = buildCurriculum();
    final nodes = flattenCurriculum(stages);

    test('covers every ayah of every surah it lists, exactly once', () {
      final seen = <String, int>{};
      for (final node in nodes) {
        for (final key in node.verseKeys) {
          seen[key] = (seen[key] ?? 0) + 1;
        }
      }
      final expected = juzAmmaAyahCounts.values.fold(0, (a, b) => a + b);
      expect(seen.length, expected);
      expect(seen.values.every((c) => c == 1), isTrue, reason: 'no ayah is in two lessons');
    });

    test('starts with the whole of An-Nas', () {
      expect(nodes.first.surah, 114);
      expect(nodes.first.title, 'An-Nas');
      expect(nodes.first.ayahCount, 6);
    });

    test('short surahs stay whole and long ones split evenly', () {
      // Every surah of seven ayahs or fewer is one lesson.
      for (final entry in juzAmmaAyahCounts.entries) {
        final forSurah = nodes.where((n) => n.surah == entry.key).toList();
        if (entry.value <= 7) {
          expect(forSurah.length, 1, reason: 'surah ${entry.key} should be one lesson');
        } else {
          // No lesson is more than one ayah longer than another in the same surah.
          final sizes = forSurah.map((n) => n.ayahCount).toList();
          expect(sizes.reduce((a, b) => a > b ? a : b) -
              sizes.reduce((a, b) => a < b ? a : b), lessThanOrEqualTo(1));
          expect(sizes.every((s) => s >= 3 && s <= 5), isTrue,
              reason: 'surah ${entry.key} has lessons of $sizes');
        }
      }
    });

    test('node ids are unique and stable', () {
      expect(nodes.map((n) => n.id).toSet().length, nodes.length);
      expect(nodes.first.id, '114:1-6');
    });

    test('a split surah says which ayahs it covers', () {
      final split = nodes.firstWhere((n) => n.surah == 78);
      expect(split.title, 'An-Naba 1–5');
    });
  });

  group('lesson building', () {
    final ayahs = [_ayah('114:1', 4), _ayah('114:2', 3), _ayah('114:3', 5)];
    final pool = [_ayah('114:4', 4), _ayah('114:5', 4), _ayah('114:6', 4)];

    test('builds the asked-for number of exercises and mixes the three kinds', () {
      final made = buildLesson(ayahs: ayahs, pool: pool, random: Random(7), count: 6);
      expect(made.length, 6);
      expect(made.whereType<ChooseWordExercise>(), isNotEmpty);
      expect(made.whereType<MatchMeaningExercise>(), isNotEmpty);
      expect(made.whereType<OrderWordsExercise>(), isNotEmpty);
    });

    test('every question has one right answer among four distinct options', () {
      final made = buildLesson(ayahs: ayahs, pool: pool, random: Random(3), count: 9);
      for (final exercise in made) {
        switch (exercise) {
          case ChooseWordExercise e:
            expect(e.options.length, 4);
            expect(e.options.toSet().length, 4, reason: 'no repeated option');
            expect(e.options[e.answerIndex], e.words[e.blankIndex]);
          case MatchMeaningExercise e:
            expect(e.options.length, 4);
            expect(e.options.toSet().length, 4);
            expect(e.answerIndex, inInclusiveRange(0, 3));
          case OrderWordsExercise e:
            expect(e.shuffled.length, e.correct.length);
            expect(e.shuffled.toSet(), e.correct.toSet());
            expect(e.shuffled.join(' '), isNot(e.correct.join(' ')),
                reason: 'the answer must not already be laid out');
        }
      }
    });

    test('the same seed builds the same lesson', () {
      String shape(List<Exercise> l) => l.map((e) => '${e.runtimeType}/${e.verseKey}').join(',');
      expect(
        shape(buildLesson(ayahs: ayahs, pool: pool, random: Random(11))),
        shape(buildLesson(ayahs: ayahs, pool: pool, random: Random(11))),
      );
    });

    test('ayahs whose words and meanings do not line up are skipped', () {
      const broken = AyahWords(verseKey: '1:1', arabic: ['a', 'b'], meanings: ['only one']);
      expect(broken.isUsable, isFalse);
      expect(buildLesson(ayahs: [broken], pool: pool, random: Random(1)), isEmpty);
    });

    test('a word with no meaning of its own does not lose the whole ayah', () {
      // The word-by-word data folds particles into the word beside them, so
      // some meanings are empty. Al-Falaq 1 looks like this.
      const withGaps = AyahWords(
        verseKey: '113:1',
        arabic: ['qul', 'a-uthu', 'bi-rabbi', 'al-falaq'],
        meanings: ['say', '', 'with the Lord of', 'the daybreak'],
      );
      expect(withGaps.isUsable, isTrue);
      expect(withGaps.translatedWords, [0, 2, 3]);

      final made = buildLesson(ayahs: [withGaps], pool: pool, random: Random(2), count: 4);
      expect(made, isNotEmpty);
      for (final e in made.whereType<MatchMeaningExercise>()) {
        expect(e.arabic, isNot('a-uthu'), reason: 'it has no meaning to ask for');
        expect(e.options.every((o) => o.trim().isNotEmpty), isTrue);
      }
    });

    test('never asks the same thing twice in one lesson', () {
      final made = buildLesson(ayahs: ayahs, pool: pool, random: Random(13), count: 12);
      final seen = <String>{};
      for (final e in made) {
        final signature = switch (e) {
          ChooseWordExercise e => 'blank:${e.verseKey}:${e.blankIndex}',
          MatchMeaningExercise e => 'mean:${e.verseKey}:${e.arabic}',
          OrderWordsExercise e => 'order:${e.verseKey}',
        };
        expect(seen.add(signature), isTrue, reason: '$signature was asked twice');
      }
    });

    test('too small a pool makes no question rather than an unfair one', () {
      final made = buildLesson(
        ayahs: [_ayah('112:1', 2)],
        pool: const [],
        random: Random(5),
      );
      // Two words cannot fill four options, and ordering needs three words.
      expect(made, isEmpty);
    });
  });
}

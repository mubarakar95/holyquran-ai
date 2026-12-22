import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_easy_native/core/journey/ayah_words.dart';
import 'package:quran_easy_native/core/journey/curriculum.dart';
import 'package:quran_easy_native/core/journey/plan.dart';
import 'package:quran_easy_native/core/journey/review.dart';
import 'package:quran_easy_native/core/journey/training.dart';
import 'package:quran_easy_native/core/services/local_storage_service.dart';
import 'package:quran_easy_native/providers/journey_provider.dart';
import 'package:quran_easy_native/providers/service_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final monday = DateTime(2026, 3, 9, 9);

  group('lessons', () {
    test('cover every ayah of the Quran once, each inside one juz', () {
      var total = 0;
      for (var surah = 1; surah <= 114; surah++) {
        var next = 1;
        for (final node in nodesForSurah(surah)) {
          expect(node.fromAyah, next, reason: node.id);
          expect(juzOf(surah, node.fromAyah), juzOf(surah, node.toAyah), reason: node.id);
          next = node.toAyah + 1;
        }
        expect(next - 1, ayahsIn(surah));
        total += next - 1;
      }
      expect(total, 6236);
    });

    test('either order of the whole Quran holds the same lessons', () {
      Set<String> ids(HifzGoal goal) =>
          {for (final n in flattenCurriculum(buildCurriculum(HifzPlan(goal: goal)))) n.id};
      final all = {
        for (var s = 1; s <= 114; s++)
          for (final n in nodesForSurah(s)) n.id
      };
      expect(ids(HifzGoal.wholeFromEnd), all);
      expect(ids(HifzGoal.wholeFromStart), all);
    });

    test('juz begin where they should', () {
      expect(juzOf(1, 1), 1);
      expect(juzOf(2, 141), 1);
      expect(juzOf(2, 142), 2);
      expect(juzOf(114, 6), 30);
      final juz2 = flattenCurriculum(buildCurriculum(const HifzPlan(goal: HifzGoal.juz, number: 2)));
      expect((juz2.first.fromAyah, juz2.last.toAyah), (142, 252));
    });

    test('an id leads back to its lesson', () {
      final node = nodesForSurah(18)[3];
      final back = JourneyNode.fromId(node.id);
      expect((back.surah, back.fromAyah, back.toAyah), (node.surah, node.fromAyah, node.toAyah));
    });
  });

  group('the finish date', () {
    test('counts only the chosen days', () {
      const plan = HifzPlan(days: {1, 3});
      expect(plan.finishDate(1, monday)!.day, 9);
      expect(plan.finishDate(2, monday)!.day, 11);
      expect(plan.finishDate(3, monday)!.day, 16);
      expect(plan.finishDate(4, monday)!.day, 18);
    });

    test('is empty with nothing left or no days', () {
      expect(const HifzPlan().finishDate(0, monday), isNull);
      expect(const HifzPlan(days: {}).finishDate(5, monday), isNull);
    });

    test('goes faster with more each day', () {
      expect(const HifzPlan(newPerDay: 3).finishDate(7, monday)!.day, 11);
    });
  });

  group('a day of training', () {
    final path = flattenCurriculum(buildCurriculum());
    DaySession day(Map<String, Mastery> mastery,
            {HifzPlan plan = const HifzPlan(), Map<String, Track> done = const {}}) =>
        sessionFor(plan: plan, path: path, mastery: mastery, doneToday: done, now: monday);
    final past = monday.subtract(const Duration(days: 1));

    test('starts with the first lesson of the path', () {
      final today = day({});
      expect(today.next!.id, path.first.id);
      expect(today.nextTrack, Track.fresh);
    });

    test('sorts what is due into recent and older', () {
      final today = day({
        path[0].id: Mastery(level: 4, due: past, attempts: 4),
        path[1].id: Mastery(level: 1, due: past, attempts: 1),
        path[2].id: Mastery(level: 2, due: monday.add(const Duration(days: 3)), attempts: 2),
      });
      expect(today.todo[Track.older]!.single.id, path[0].id);
      expect(today.todo[Track.recent]!.single.id, path[1].id);
      expect(today.todo[Track.fresh]!.single.id, path[3].id);
    });

    test('takes nothing new after a lesson that was not passed', () {
      final today = day({path[0].id: Mastery(level: 0, due: past, attempts: 1)});
      expect(today.todo[Track.fresh], isEmpty);
      expect(today.next!.id, path[0].id);
    });

    test('takes nothing new on a day off, but still reviews', () {
      final today = day({path[0].id: Mastery(level: 1, due: past, attempts: 1)}, plan: const HifzPlan(days: {5}));
      expect(today.todo[Track.fresh], isEmpty);
      expect(today.todo[Track.recent], hasLength(1));
    });

    test('never asks for more than five reviews of a kind', () {
      final today = day({for (final n in path.take(20)) n.id: Mastery(level: 1, due: past, attempts: 1)});
      expect(today.todo[Track.recent], hasLength(5));
    });
  });

  group('kept progress', () {
    Future<ProviderContainer> open() async {
      final container = ProviderContainer(
        overrides: [localStorageServiceProvider.overrideWithValue(await LocalStorageService.create())],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('plan, lessons and the day survive a restart', () async {
      SharedPreferences.setMockInitialValues({});
      final first = await open();
      final notifier = first.read(journeyProvider.notifier)
        ..setPlan(const HifzPlan(goal: HifzGoal.surah, number: 67, newPerDay: 2, days: {1, 2}));
      final node = first.read(journeyProvider).allNodes.first;
      notifier.recordLesson(node.id, 1, monday);
      notifier.recordLesson(node.id, 1, monday);

      final again = (await open()).read(journeyProvider);
      expect(again.plan.number, 67);
      expect(again.plan.days, {1, 2});
      expect(again.trainedOn(monday), isTrue);
      final today = again.today(monday);
      expect(today.done[Track.fresh], 1, reason: 'repeating a lesson counts once');
      expect(today.todo[Track.fresh], hasLength(1));
    });

    test('a new plan keeps what was learned under the old one', () async {
      SharedPreferences.setMockInitialValues({});
      final notifier = (await open()).read(journeyProvider.notifier)..recordLesson('112:1-4', 1, monday);
      notifier.setPlan(const HifzPlan(goal: HifzGoal.wholeFromEnd));
      expect(notifier.state.nodesStarted, 1);
    });

    test('a surah marked as known is held, reviewed and can be taken back', () async {
      SharedPreferences.setMockInitialValues({});
      final notifier = (await open()).read(journeyProvider.notifier)..markKnown(36, monday);
      expect(notifier.state.knows(36), isTrue);
      expect(notifier.state.ayahsHeld, 83);
      expect(juzCoverage(notifier.state.mastery)[22], greaterThan(0));
      final due = notifier.state.mastery.values.map((m) => m.due!);
      expect(due.every((d) => d.isAfter(monday) && d.isBefore(monday.add(const Duration(days: 16)))), isTrue);

      final reviewed = nodesForSurah(36).first.id;
      notifier.recordLesson(reviewed, 1, monday);
      notifier.unmarkKnown(36);
      expect(notifier.state.mastery.keys, [reviewed]);
    });

    test('knowing a surah further on does not lock it or open what is before', () {
      final states = nodeStates(
        orderedNodeIds: ['a', 'b', 'c'],
        mastery: {'c': Mastery.alreadyKnown(monday.add(const Duration(days: 2)))},
        now: monday,
      );
      expect(states['a'], NodeState.open);
      expect(states['b'], NodeState.locked);
      expect(states['c'], isNot(NodeState.locked));
    });
  });

  test('a streak runs over today not being started', () {
    final days = {7, 8};
    expect(trainingStreak((d) => days.contains(d.day), monday), 2);
    expect(trainingStreak((d) => days.contains(d.day), DateTime(2026, 3, 10)), 0);
  });
}

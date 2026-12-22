import 'curriculum.dart';
import 'plan.dart';
import 'review.dart';

/// The three strands of a day of hifz, as it is traditionally taught.
enum Track {
  /// Sabaq: what is being learned today.
  fresh,

  /// Sabqi: what was learned lately and is still settling.
  recent,

  /// Manzil: what is held, gone over so that it stays.
  older;

  static Track of(Mastery? held) {
    if (held == null || held.isNew) return Track.fresh;
    return held.level <= 2 ? Track.recent : Track.older;
  }
}

/// At most this many reviews of each kind are asked for in a day, so a week
/// away does not come back as a wall.
const _reviewsPerTrack = 5;

/// Today's lessons: what is left, and what is done.
class DaySession {
  final Map<Track, List<JourneyNode>> todo;
  final Map<Track, int> done;

  const DaySession({required this.todo, required this.done});

  int get left => todo.values.fold(0, (sum, nodes) => sum + nodes.length);
  int get finished => done.values.fold(0, (sum, n) => sum + n);
  int get total => left + finished;
  double get progress => total == 0 ? 0 : finished / total;

  /// What to do now. New work comes first, while the mind is fresh, unless the
  /// lesson before it has not been passed.
  JourneyNode? get next => nextTrack == null ? null : todo[nextTrack]!.first;

  Track? get nextTrack {
    for (final track in Track.values) {
      if (todo[track]!.isNotEmpty) return track;
    }
    return null;
  }
}

/// Works out today from the plan, what is held, and [doneToday] (lesson to the
/// strand it was done under).
DaySession sessionFor({
  required HifzPlan plan,
  required List<JourneyNode> path,
  required Map<String, Mastery> mastery,
  required Map<String, Track> doneToday,
  required DateTime now,
}) {
  final done = {for (final t in Track.values) t: doneToday.values.where((d) => d == t).length};
  final reviews = {for (final t in Track.values) t: <JourneyNode>[]};

  // Everything held is kept up, even what an earlier plan covered.
  final due = dueForReview(orderedNodeIds: mastery.keys.toList(), mastery: mastery, now: now, limit: null);
  for (final id in due) {
    final track = Track.of(mastery[id]);
    if (reviews[track]!.length + done[track]! < _reviewsPerTrack) reviews[track]!.add(JourneyNode.fromId(id));
  }

  final fresh = <JourneyNode>[];
  final wanted = plan.trainsOn(now) ? plan.newPerDay - done[Track.fresh]! : 0;
  for (final node in path) {
    if (fresh.length >= wanted) break;
    final held = mastery[node.id];
    if (held == null || held.isNew) {
      fresh.add(node);
    } else if (held.level < 1) {
      break; // Not passed yet: it is in the reviews, and comes before new work.
    }
  }

  return DaySession(todo: {...reviews, Track.fresh: fresh}, done: done);
}

/// Days in a row with a lesson done. Today not being started yet does not
/// break the run.
int trainingStreak(bool Function(DateTime day) trained, DateTime today) {
  var day = DateTime(today.year, today.month, today.day, 12);
  if (!trained(day)) day = day.subtract(const Duration(days: 1));
  var count = 0;
  while (trained(day)) {
    count++;
    day = day.subtract(const Duration(days: 1));
  }
  return count;
}

List<int>? _wordsPerJuz;

/// How much of each juz is held, 0 to 1, by its words. The first is juz 1.
List<double> juzCoverage(Map<String, Mastery> mastery) {
  final totals = _wordsPerJuz ??= () {
    final sums = List.filled(30, 0);
    for (var surah = 1; surah <= 114; surah++) {
      for (final node in nodesForSurah(surah)) {
        sums[node.juz - 1] += node.wordCount;
      }
    }
    return sums;
  }();
  final held = List.filled(30, 0);
  for (final entry in mastery.entries) {
    if (entry.value.level < 1) continue;
    final node = JourneyNode.fromId(entry.key);
    held[node.juz - 1] += node.wordCount;
  }
  return [for (var i = 0; i < 30; i++) (held[i] / totals[i]).clamp(0.0, 1.0)];
}

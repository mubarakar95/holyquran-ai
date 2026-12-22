import 'dart:math' as math;

/// How well a node is held, and when it should come back.
///
/// There are no lives and nothing is ever locked after a mistake: a shaky
/// lesson simply returns sooner.
class Mastery {
  /// 0 to [maxLevel]. 0 means it has been seen but is not held yet.
  final int level;

  /// How much the gap grows each time. Starts at 2.0, like SM-2.
  final double ease;

  /// When this node is worth seeing again. Null means it is due now.
  final DateTime? due;

  final int attempts;

  /// Marked by the reader as learned before, and not yet gone over here.
  final bool known;

  const Mastery({this.level = 0, this.ease = 2.0, this.due, this.attempts = 0, this.known = false});

  /// Something learned before using the app: held well, and due for a first
  /// review on [due].
  const Mastery.alreadyKnown(DateTime this.due)
      : level = 3,
        ease = 2.0,
        attempts = 1,
        known = true;

  static const maxLevel = 5;
  static const _minEase = 1.3;
  static const _maxEase = 2.8;

  /// Days to wait at each level before the ease is applied.
  static const _baseDays = <int>[0, 1, 3, 7, 16, 35];

  bool get isNew => attempts == 0;
  bool get isMastered => level >= maxLevel;

  /// Slipping: it was missed last time, or keeps being missed.
  bool get isWeak => !isNew && (level == 0 || ease < 1.9);

  bool isDue(DateTime now) => due == null || !due!.isAfter(now);

  /// Folds one lesson result in. [score] is the share of answers right, 0 to 1.
  Mastery afterLesson(double score, DateTime now) {
    final clamped = score.clamp(0.0, 1.0);
    final int nextLevel;
    final double nextEase;
    if (clamped >= 0.8) {
      nextLevel = math.min(level + 1, maxLevel);
      nextEase = (ease + 0.05).clamp(_minEase, _maxEase);
    } else if (clamped >= 0.5) {
      nextLevel = level;
      nextEase = (ease - 0.05).clamp(_minEase, _maxEase);
    } else {
      nextLevel = math.max(level - 1, 0);
      nextEase = (ease - 0.15).clamp(_minEase, _maxEase);
    }
    return Mastery(
      level: nextLevel,
      ease: nextEase,
      due: _nextDue(nextLevel, nextEase, now),
      attempts: attempts + 1,
    );
  }

  static DateTime? _nextDue(int level, double ease, DateTime now) {
    if (level <= 0) return null; // Comes straight back.
    final days = _baseDays[math.min(level, _baseDays.length - 1)] * (ease / 2.0);
    return now.add(Duration(minutes: (days * 24 * 60).round()));
  }

  Map<String, dynamic> toJson() => {
        'level': level,
        'ease': ease,
        if (due != null) 'due': due!.toIso8601String(),
        'attempts': attempts,
        if (known) 'known': true,
      };

  factory Mastery.fromJson(Map<String, dynamic> json) => Mastery(
        level: (json['level'] as num?)?.toInt() ?? 0,
        ease: (json['ease'] as num?)?.toDouble() ?? 2.0,
        due: json['due'] == null ? null : DateTime.tryParse(json['due'] as String),
        attempts: (json['attempts'] as num?)?.toInt() ?? 0,
        known: json['known'] == true,
      );
}

/// Whether a node can be opened yet, and why it is being shown.
enum NodeState {
  /// Earlier nodes still need a first pass.
  locked,

  /// Never attempted, and ready to start.
  open,

  /// Held, and not due for review.
  resting,

  /// Held before, but it is time to go over it again.
  due,

  /// Finished at the top level and not due.
  mastered,
}

/// Decides the state of each node from the saved mastery.
///
/// A node opens once the one before it has been passed at least once
/// ([Mastery.level] of 1 or more), so a weak lesson never blocks the path for
/// long: repeating it is enough.
Map<String, NodeState> nodeStates({
  required List<String> orderedNodeIds,
  required Map<String, Mastery> mastery,
  required DateTime now,
}) {
  final states = <String, NodeState>{};
  var reachable = true;
  for (final id in orderedNodeIds) {
    final held = mastery[id];
    if (held == null || held.isNew) {
      states[id] = reachable ? NodeState.open : NodeState.locked;
      reachable = false; // Nothing past the first unseen node is open yet.
      continue;
    }
    if (held.isDue(now)) {
      states[id] = NodeState.due;
    } else {
      states[id] = held.isMastered ? NodeState.mastered : NodeState.resting;
    }
    // What was learned before is never locked, wherever it sits on the path.
    reachable = reachable && held.level >= 1;
  }
  return states;
}

/// Today's review list, the longest-overdue first. Never-seen nodes are left
/// out: they belong to the path, not to review.
List<String> dueForReview({
  required List<String> orderedNodeIds,
  required Map<String, Mastery> mastery,
  required DateTime now,
  int? limit = 10,
}) {
  final due = <MapEntry<String, DateTime>>[];
  for (final id in orderedNodeIds) {
    final held = mastery[id];
    if (held == null || held.isNew) continue;
    if (!held.isDue(now)) continue;
    due.add(MapEntry(id, held.due ?? DateTime.fromMillisecondsSinceEpoch(0)));
  }
  due.sort((a, b) => a.value.compareTo(b.value));
  return [for (final e in limit == null ? due : due.take(limit)) e.key];
}

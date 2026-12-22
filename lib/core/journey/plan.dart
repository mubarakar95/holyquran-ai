/// What someone is memorising.
enum HifzGoal { juzAmma, juz, surah, wholeFromEnd, wholeFromStart }

/// A self-set plan: what to memorise, how much new each day, and on which days.
class HifzPlan {
  final HifzGoal goal;

  /// The juz or surah, for the goals that name one.
  final int number;

  /// New lessons on each training day.
  final int newPerDay;

  /// Days new lessons are taken, 1 for Monday to 7 for Sunday. Reviews come on
  /// every day.
  final Set<int> days;

  const HifzPlan({
    this.goal = HifzGoal.juzAmma,
    this.number = 30,
    this.newPerDay = 1,
    this.days = const {1, 2, 3, 4, 5, 6, 7},
  });

  HifzPlan copyWith({HifzGoal? goal, int? number, int? newPerDay, Set<int>? days}) => HifzPlan(
        goal: goal ?? this.goal,
        number: number ?? this.number,
        newPerDay: newPerDay ?? this.newPerDay,
        days: days ?? this.days,
      );

  bool trainsOn(DateTime day) => days.contains(day.weekday);

  /// The day the last of [lessons] new lessons is learned, starting [from].
  /// Null when no day is set aside, or there is nothing left.
  DateTime? finishDate(int lessons, DateTime from) {
    if (lessons <= 0 || days.isEmpty || newPerDay <= 0) return null;
    final sessions = (lessons + newPerDay - 1) ~/ newPerDay;
    final weeks = (sessions - 1) ~/ days.length;
    var left = sessions - weeks * days.length;
    var day = DateTime(from.year, from.month, from.day + weeks * 7, 12);
    while (true) {
      if (trainsOn(day)) left--;
      if (left == 0) return day;
      day = DateTime(day.year, day.month, day.day + 1, 12);
    }
  }

  Map<String, dynamic> toJson() => {
        'goal': goal.name,
        'number': number,
        'newPerDay': newPerDay,
        'days': days.toList(),
      };

  factory HifzPlan.fromJson(Map<String, dynamic> json) => HifzPlan(
        goal: HifzGoal.values.asNameMap()[json['goal']] ?? HifzGoal.juzAmma,
        number: (json['number'] as num?)?.toInt() ?? 30,
        newPerDay: (json['newPerDay'] as num?)?.toInt() ?? 1,
        days: {
          for (final d in json['days'] as List? ?? const [1, 2, 3, 4, 5, 6, 7]) (d as num).toInt()
        },
      );
}

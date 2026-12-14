import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'service_providers.dart';

const _logKey = 'quran-reading-log';
const _goalKey = 'quran-daily-page-goal';

/// Which mushaf pages were read on which day. Kept on this device only.
class ReadingProgress {
  /// `yyyy-mm-dd` to the pages read that day.
  final Map<String, Set<int>> days;
  final int dailyGoal;

  const ReadingProgress({this.days = const {}, this.dailyGoal = 1});

  static String dayKey(DateTime day) =>
      '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  int pagesOn(DateTime day) => days[dayKey(day)]?.length ?? 0;

  /// Days in a row with at least one page. Today not being read yet does not
  /// break the run.
  int streak(DateTime today) {
    var day = DateTime(today.year, today.month, today.day, 12);
    if (pagesOn(day) == 0) day = day.subtract(const Duration(days: 1));
    var count = 0;
    while (pagesOn(day) > 0) {
      count++;
      day = day.subtract(const Duration(days: 1));
    }
    return count;
  }

  int get totalPagesRead => {for (final pages in days.values) ...pages}.length;

  ReadingProgress copyWith({Map<String, Set<int>>? days, int? dailyGoal}) =>
      ReadingProgress(days: days ?? this.days, dailyGoal: dailyGoal ?? this.dailyGoal);
}

class ReadingProgressNotifier extends StateNotifier<ReadingProgress> {
  final SharedPreferences _prefs;

  ReadingProgressNotifier(this._prefs) : super(_load(_prefs));

  static ReadingProgress _load(SharedPreferences prefs) {
    final days = <String, Set<int>>{};
    try {
      final raw = jsonDecode(prefs.getString(_logKey) ?? '{}') as Map<String, dynamic>;
      for (final entry in raw.entries) {
        days[entry.key] = (entry.value as List).cast<int>().toSet();
      }
    } catch (_) {
      // An unreadable log starts again rather than stopping the app.
    }
    return ReadingProgress(days: days, dailyGoal: prefs.getInt(_goalKey) ?? 1);
  }

  void markRead(int page, [DateTime? now]) {
    final key = ReadingProgress.dayKey(now ?? DateTime.now());
    if (state.days[key]?.contains(page) ?? false) return;
    final days = {...state.days, key: {...?state.days[key], page}};
    state = state.copyWith(days: days);
    _prefs.setString(_logKey, jsonEncode({for (final e in days.entries) e.key: e.value.toList()}));
  }

  void setDailyGoal(int pages) {
    state = state.copyWith(dailyGoal: pages);
    _prefs.setInt(_goalKey, pages);
  }
}

final readingProgressProvider =
    StateNotifierProvider<ReadingProgressNotifier, ReadingProgress>((ref) {
  return ReadingProgressNotifier(ref.watch(localStorageServiceProvider).prefs);
});

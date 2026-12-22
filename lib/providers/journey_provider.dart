import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/journey/ayah_words.dart';
import '../core/journey/curriculum.dart';
import '../core/journey/exercises.dart';
import '../core/journey/plan.dart';
import '../core/journey/review.dart';
import '../core/journey/training.dart';
import '../core/services/recite_server.dart';
import 'reading_progress_provider.dart';
import 'recite_provider.dart';
import 'service_providers.dart';
import 'settings_provider.dart';

const _masteryKey = 'quran-journey-mastery';
const _planKey = 'quran-hifz-plan';
const _logKey = 'quran-hifz-log';

/// The plan, its path, and what is held. Kept on this device only.
class JourneyState {
  /// Null until the reader has made one; the path is then Juz Amma.
  final HifzPlan? chosenPlan;
  final List<JourneyStage> stages;
  final Map<String, Mastery> mastery;

  /// `yyyy-mm-dd` to the lessons done that day, and under which strand.
  final Map<String, Map<String, Track>> log;

  JourneyState({
    this.chosenPlan,
    required this.stages,
    required this.mastery,
    this.log = const {},
  });

  HifzPlan get plan => chosenPlan ?? const HifzPlan();

  late final List<JourneyNode> allNodes = flattenCurriculum(stages);
  late final List<String> orderedIds = [for (final n in allNodes) n.id];

  Map<String, NodeState> statesAt(DateTime now) => nodeStates(orderedNodeIds: orderedIds, mastery: mastery, now: now);

  DaySession today(DateTime now) => sessionFor(
        plan: plan,
        path: allNodes,
        mastery: mastery,
        doneToday: log[ReadingProgress.dayKey(now)] ?? const {},
        now: now,
      );

  bool trainedOn(DateTime day) => log[ReadingProgress.dayKey(day)]?.isNotEmpty ?? false;
  int streak(DateTime now) => trainingStreak(trainedOn, now);

  /// Lessons of this plan learned so far.
  late final int nodesStarted = allNodes.where((n) => !(mastery[n.id]?.isNew ?? true)).length;
  late final int nodesMastered = allNodes.where((n) => mastery[n.id]?.isMastered ?? false).length;

  /// Ayahs held across every plan.
  late final int ayahsHeld =
      mastery.entries.where((e) => e.value.level >= 1).fold(0, (sum, e) => sum + JourneyNode.fromId(e.key).ayahCount);

  /// Lessons that keep slipping, the shakiest first.
  List<JourneyNode> get weakSpots {
    final weak = mastery.entries.where((e) => e.value.isWeak).toList()
      ..sort((a, b) => a.value.ease.compareTo(b.value.ease));
    return [for (final e in weak) JourneyNode.fromId(e.key)];
  }

  DateTime? finishDate(DateTime now) {
    final doneNew = log[ReadingProgress.dayKey(now)]?.values.where((t) => t == Track.fresh).length ?? 0;
    // Today's share being done, the rest starts tomorrow.
    final from = doneNew >= plan.newPerDay ? DateTime(now.year, now.month, now.day + 1) : now;
    return plan.finishDate(allNodes.length - nodesStarted, from);
  }

  bool knows(int surah) => nodesForSurah(surah).every((n) => (mastery[n.id]?.level ?? 0) >= 1);

  JourneyState _with({HifzPlan? plan, Map<String, Mastery>? mastery, Map<String, Map<String, Track>>? log}) =>
      JourneyState(
        chosenPlan: plan ?? chosenPlan,
        stages: plan == null ? stages : buildCurriculum(plan),
        mastery: mastery ?? this.mastery,
        log: log ?? this.log,
      );
}

class JourneyNotifier extends StateNotifier<JourneyState> {
  final SharedPreferences _prefs;

  JourneyNotifier(this._prefs) : super(_load(_prefs));

  static JourneyState _load(SharedPreferences prefs) {
    // Anything unreadable starts again rather than stopping the app.
    T read<T>(String key, T Function(Map<String, dynamic> json) parse, T otherwise) {
      final raw = prefs.getString(key);
      if (raw == null) return otherwise;
      try {
        return parse(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        return otherwise;
      }
    }

    final plan = read<HifzPlan?>(_planKey, HifzPlan.fromJson, null);
    return JourneyState(
      chosenPlan: plan,
      stages: buildCurriculum(plan ?? const HifzPlan()),
      mastery: read(
        _masteryKey,
        (json) => {
          for (final e in json.entries) e.key: Mastery.fromJson(Map<String, dynamic>.from(e.value as Map)),
        },
        const {},
      ),
      log: read(
        _logKey,
        (json) => {
          for (final day in json.entries)
            day.key: {
              for (final e in (day.value as Map).entries) e.key as String: Track.values.byName(e.value as String),
            },
        },
        const {},
      ),
    );
  }

  void setPlan(HifzPlan plan) {
    state = state._with(plan: plan);
    _prefs.setString(_planKey, jsonEncode(plan.toJson()));
  }

  /// Records a finished lesson. [score] is the share of answers right.
  void recordLesson(String nodeId, double score, [DateTime? at]) {
    final now = at ?? DateTime.now();
    final held = state.mastery[nodeId];
    final day = ReadingProgress.dayKey(now);
    state = state._with(
      mastery: {...state.mastery, nodeId: (held ?? const Mastery()).afterLesson(score, now)},
      log: {
        ...state.log,
        // A lesson repeated on the same day still counts once.
        day: {nodeId: Track.of(held), ...?state.log[day]},
      },
    );
    _saveMastery();
    _prefs.setString(
      _logKey,
      jsonEncode({
        for (final d in state.log.entries) d.key: {for (final e in d.value.entries) e.key: e.value.name},
      }),
    );
  }

  /// Counts [surah] as learned before. Its first reviews are spread over the
  /// next two weeks, and what has been studied here is left as it is.
  void markKnown(int surah, [DateTime? at]) {
    final now = at ?? DateTime.now();
    final nodes = nodesForSurah(surah);
    state = state._with(mastery: {
      ...state.mastery,
      for (var i = 0; i < nodes.length; i++)
        if ((state.mastery[nodes[i].id]?.level ?? 0) < 1)
          nodes[i].id: Mastery.alreadyKnown(now.add(Duration(days: 1 + (surah + i) % 14))),
    });
    _saveMastery();
  }

  /// Takes back [markKnown], keeping anything gone over since.
  void unmarkKnown(int surah) {
    final ids = {for (final n in nodesForSurah(surah)) n.id};
    state = state._with(mastery: {
      for (final e in state.mastery.entries)
        if (!(ids.contains(e.key) && e.value.known)) e.key: e.value,
    });
    _saveMastery();
  }

  void _saveMastery() => _prefs.setString(
        _masteryKey,
        jsonEncode({for (final e in state.mastery.entries) e.key: e.value.toJson()}),
      );
}

final journeyProvider = StateNotifierProvider<JourneyNotifier, JourneyState>((ref) {
  return JourneyNotifier(ref.watch(localStorageServiceProvider).prefs);
});

/// The words and meanings for one node, plus the rest of its surah as a pool
/// of plausible wrong answers.
class NodeWords {
  final List<AyahWords> ayahs;
  final List<AyahWords> pool;

  const NodeWords({required this.ayahs, required this.pool});

  bool get isPlayable => ayahs.any((a) => a.isUsable);
}

final nodeWordsProvider = FutureProvider.autoDispose.family<NodeWords, String>((ref, nodeId) async {
  final node = JourneyNode.fromId(nodeId);

  final data = ref.read(quranDataServiceProvider);
  final language = ref.watch(settingsProvider.select((s) => s.language));
  var wbw = const <String, List<String>>{};
  try {
    wbw = await ref.watch(meaningsServiceProvider).words(language, node.surah);
  } catch (_) {
    // Offline and not kept yet: the lesson goes on without meaning questions,
    // and asks again the next time it is opened.
  }

  Future<AyahWords?> wordsFor(int surah, int ayah) async {
    final key = '$surah:$ayah';
    final text = await data.getAyahArabicText(surah, ayah);
    if (text == null) return null;
    final arabic = text.split(RegExp(r'\s+')).where((w) => w.trim().isNotEmpty).toList();
    return AyahWords(
      verseKey: key,
      arabic: arabic,
      meanings: wbw[key] ?? List.filled(arabic.length, ''),
    );
  }

  final ayahs = <AyahWords>[];
  for (final a in [for (var i = node.fromAyah; i <= node.toAyah; i++) i]) {
    final words = await wordsFor(node.surah, a);
    if (words != null) ayahs.add(words);
  }

  // Wrong answers come from the same surah, so they look like they belong.
  // Nearby ayahs are enough for the long ones.
  final total = ayahsIn(node.surah);
  final pool = <AyahWords>[];
  for (var a = max(1, node.fromAyah - 40); a <= min(total, node.toAyah + 40); a++) {
    if (a >= node.fromAyah && a <= node.toAyah) continue;
    final words = await wordsFor(node.surah, a);
    if (words != null && words.isUsable) pool.add(words);
  }

  return NodeWords(ayahs: ayahs, pool: pool);
});

/// Whether lessons can include reciting: a phone whose build has the
/// recitation checker. Without it, lessons fall back to the text questions.
final reciteAvailableProvider = FutureProvider<bool>((ref) async {
  if (!ReciteController.supported) return false;
  return ReciteServer.installed();
});

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/journey/curriculum.dart';
import '../core/journey/exercises.dart';
import '../core/journey/review.dart';
import '../core/services/recite_server.dart';
import 'recite_provider.dart';
import 'service_providers.dart';

const _masteryKey = 'quran-journey-mastery';

/// The path and how far along it the reader is. Kept on this device only.
class JourneyState {
  final List<JourneyStage> stages;
  final Map<String, Mastery> mastery;

  const JourneyState({required this.stages, required this.mastery});

  List<JourneyNode> get allNodes => flattenCurriculum(stages);
  List<String> get orderedIds => [for (final n in allNodes) n.id];

  Map<String, NodeState> statesAt(DateTime now) =>
      nodeStates(orderedNodeIds: orderedIds, mastery: mastery, now: now);

  List<String> dueAt(DateTime now) =>
      dueForReview(orderedNodeIds: orderedIds, mastery: mastery, now: now);

  int get nodesStarted => mastery.values.where((m) => !m.isNew).length;
  int get nodesMastered => mastery.values.where((m) => m.isMastered).length;

  /// The node to offer on the practice screen: the first one due, else the
  /// first one not yet seen.
  JourneyNode? nextUp(DateTime now) {
    final due = dueAt(now);
    if (due.isNotEmpty) {
      return allNodes.where((n) => n.id == due.first).firstOrNull;
    }
    final states = statesAt(now);
    return allNodes.where((n) => states[n.id] == NodeState.open).firstOrNull;
  }
}

class JourneyNotifier extends StateNotifier<JourneyState> {
  final SharedPreferences _prefs;

  JourneyNotifier(this._prefs)
      : super(JourneyState(stages: buildCurriculum(), mastery: _load(_prefs)));

  static Map<String, Mastery> _load(SharedPreferences prefs) {
    try {
      final raw = jsonDecode(prefs.getString(_masteryKey) ?? '{}') as Map<String, dynamic>;
      return {
        for (final e in raw.entries)
          e.key: Mastery.fromJson(Map<String, dynamic>.from(e.value as Map)),
      };
    } catch (_) {
      // Unreadable progress starts again rather than stopping the app.
      return {};
    }
  }

  /// Records a finished lesson. [score] is the share of answers right.
  void recordLesson(String nodeId, double score, [DateTime? at]) {
    final now = at ?? DateTime.now();
    final held = state.mastery[nodeId] ?? const Mastery();
    final mastery = {...state.mastery, nodeId: held.afterLesson(score, now)};
    state = JourneyState(stages: state.stages, mastery: mastery);
    _prefs.setString(
      _masteryKey,
      jsonEncode({for (final e in mastery.entries) e.key: e.value.toJson()}),
    );
  }

  void reset() {
    state = JourneyState(stages: state.stages, mastery: const {});
    _prefs.remove(_masteryKey);
  }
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

final nodeWordsProvider = FutureProvider.family<NodeWords, String>((ref, nodeId) async {
  final node = ref
      .read(journeyProvider)
      .allNodes
      .where((n) => n.id == nodeId)
      .firstOrNull;
  if (node == null) return const NodeWords(ayahs: [], pool: []);

  final data = ref.read(quranDataServiceProvider);
  final wbw = await data.loadMalayalamWBW();

  Future<AyahWords?> wordsFor(int surah, int ayah) async {
    final key = '$surah:$ayah';
    final text = await data.getAyahArabicText(surah, ayah);
    final meanings = wbw[key];
    if (text == null || meanings == null) return null;
    final arabic = text.split(RegExp(r'\s+')).where((w) => w.trim().isNotEmpty).toList();
    return AyahWords(verseKey: key, arabic: arabic, meanings: meanings);
  }

  final ayahs = <AyahWords>[];
  for (final a in [for (var i = node.fromAyah; i <= node.toAyah; i++) i]) {
    final words = await wordsFor(node.surah, a);
    if (words != null) ayahs.add(words);
  }

  // Wrong answers come from the same surah, so they look like they belong.
  final total = juzAmmaAyahCounts[node.surah] ?? node.toAyah;
  final pool = <AyahWords>[];
  for (var a = 1; a <= total; a++) {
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

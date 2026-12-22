import '../models/qcf4_models.dart';
import 'ayah_words.dart';
import 'plan.dart';

/// How many ayahs each surah of Juz Amma holds. These are fixed facts about
/// the mushaf, so they are kept here and the path can be built without
/// waiting for any asset to load.
const Map<int, int> juzAmmaAyahCounts = {
  78: 40,
  79: 46,
  80: 42,
  81: 29,
  82: 19,
  83: 36,
  84: 25,
  85: 22,
  86: 17,
  87: 19,
  88: 26,
  89: 30,
  90: 20,
  91: 15,
  92: 21,
  93: 11,
  94: 8,
  95: 8,
  96: 19,
  97: 5,
  98: 8,
  99: 8,
  100: 11,
  101: 11,
  102: 8,
  103: 3,
  104: 9,
  105: 5,
  106: 4,
  107: 7,
  108: 3,
  109: 6,
  110: 3,
  111: 5,
  112: 4,
  113: 5,
  114: 6,
};

/// One lesson on the path: a short run of ayahs from a single surah.
class JourneyNode {
  final int surah;
  final int fromAyah;
  final int toAyah;

  const JourneyNode({required this.surah, required this.fromAyah, required this.toAyah});

  /// The other way round from [id].
  factory JourneyNode.fromId(String id) {
    final [surah, ayahs] = id.split(':');
    final [from, to] = ayahs.split('-');
    return JourneyNode(surah: int.parse(surah), fromAyah: int.parse(from), toAyah: int.parse(to));
  }

  /// Stable across rebuilds, so saved progress survives an app update as long
  /// as the ayah grouping stays the same.
  String get id => '$surah:$fromAyah-$toAyah';

  int get ayahCount => toAyah - fromAyah + 1;

  List<String> get verseKeys => [for (var a = fromAyah; a <= toAyah; a++) '$surah:$a'];

  int get wordCount => wordsInRange(surah, fromAyah, toAyah);

  int get juz => juzOf(surah, fromAyah);

  String get surahName => SURAH_NAMES[surah]?.englishName ?? 'Surah $surah';

  /// "An-Nas" when the node is the whole surah, else "An-Naba 1–5".
  String get title {
    final whole = fromAyah == 1 && toAyah == ayahsIn(surah);
    return whole ? surahName : '$surahName $fromAyah–$toAyah';
  }
}

/// A group of nodes shown as one section of the path.
class JourneyStage {
  final String title;
  final String subtitle;
  final List<JourneyNode> nodes;

  const JourneyStage({required this.title, required this.subtitle, required this.nodes});
}

/// The surah and ayah each juz begins at.
const List<(int, int)> juzStarts = [
  (1, 1),
  (2, 142),
  (2, 253),
  (3, 93),
  (4, 24),
  (4, 148),
  (5, 82),
  (6, 111),
  (7, 88),
  (8, 41),
  (9, 93),
  (11, 6),
  (12, 53),
  (15, 1),
  (17, 1),
  (18, 75),
  (21, 1),
  (23, 1),
  (25, 21),
  (27, 56),
  (29, 46),
  (33, 31),
  (36, 28),
  (39, 32),
  (41, 47),
  (46, 1),
  (51, 31),
  (58, 1),
  (67, 1),
  (78, 1),
];

int juzOf(int surah, int ayah) {
  var juz = 1;
  for (final (s, a) in juzStarts) {
    if (surah < s || (surah == s && ayah < a)) break;
    juz++;
  }
  return juz - 1;
}

/// In Juz Amma, longer surahs are split so one lesson stays around three minutes.
const _maxAyahsPerNode = 5;

/// A surah up to this length is learned in one go, the way people actually
/// learn the short ones.
const _wholeSurahUpTo = 7;

/// Before Juz Amma the ayahs are longer, so lessons are measured in words:
/// about half a page of the mushaf at most.
const _maxWordsPerNode = 60;
const _maxAyahsByWords = 7;

final Map<int, List<JourneyNode>> _nodesBySurah = {};

/// The lessons of one surah. The same whichever plan they are reached from, so
/// what is learned under one plan still counts under the next.
List<JourneyNode> nodesForSurah(int surah) =>
    _nodesBySurah[surah] ??= surah >= 78 ? _shortNodes(surah) : _longNodes(surah);

List<JourneyNode> _shortNodes(int surah) {
  final total = ayahsIn(surah);
  if (total <= _wholeSurahUpTo) {
    return [JourneyNode(surah: surah, fromAyah: 1, toAyah: total)];
  }
  // Split evenly rather than filling from the front, so a surah of six never
  // ends in a lesson of one ayah.
  final chunks = (total + _maxAyahsPerNode - 1) ~/ _maxAyahsPerNode;
  final base = total ~/ chunks;
  final longer = total % chunks; // The first few chunks take one extra ayah.
  final nodes = <JourneyNode>[];
  var from = 1;
  for (var i = 0; i < chunks; i++) {
    final size = base + (i < longer ? 1 : 0);
    nodes.add(JourneyNode(surah: surah, fromAyah: from, toAyah: from + size - 1));
    from += size;
  }
  return nodes;
}

List<JourneyNode> _longNodes(int surah) {
  final nodes = <JourneyNode>[];
  final total = ayahsIn(surah);
  var from = 1;
  var words = 0;
  for (var a = 1; a <= total; a++) {
    final next = wordsInAyah(surah, a);
    final full = words + next > _maxWordsPerNode || a - from >= _maxAyahsByWords;
    // A lesson never runs over the start of a juz.
    if (a > from && (full || juzOf(surah, a) != juzOf(surah, from))) {
      nodes.add(JourneyNode(surah: surah, fromAyah: from, toAyah: a - 1));
      from = a;
      words = 0;
    }
    words += next;
  }
  nodes.add(JourneyNode(surah: surah, fromAyah: from, toAyah: total));
  return nodes;
}

List<JourneyNode> _nodesForRange(Iterable<int> surahs) => [for (final s in surahs) ...nodesForSurah(s)];

/// The path runs the way Juz Amma is usually learned: the last surahs first,
/// shortest to longest, working backwards towards An-Naba.
List<JourneyStage> buildJuzAmma() => [
      JourneyStage(
        title: 'The last four',
        subtitle: 'Where most people begin',
        nodes: _nodesForRange([114, 113, 112, 111]),
      ),
      JourneyStage(
        title: 'Short surahs',
        subtitle: 'Al-Kawthar to Al-Fil',
        nodes: _nodesForRange([110, 109, 108, 107, 106, 105]),
      ),
      JourneyStage(
        title: 'Al-Humazah to Al-Qadr',
        subtitle: 'A little longer each time',
        nodes: _nodesForRange([104, 103, 102, 101, 100, 99, 98, 97]),
      ),
      JourneyStage(
        title: 'Al-Alaq to Ad-Duha',
        subtitle: 'The first revelation among them',
        nodes: _nodesForRange([96, 95, 94, 93]),
      ),
      JourneyStage(
        title: 'Al-Layl to Al-Fajr',
        subtitle: 'Building stamina',
        nodes: _nodesForRange([92, 91, 90, 89]),
      ),
      JourneyStage(
        title: 'Al-Ghashiyah to An-Naba',
        subtitle: 'The long road back to the start of the juz',
        nodes: _nodesForRange([88, 87, 86, 85, 84, 83, 82, 81, 80, 79, 78]),
      ),
    ];

/// Every node on the path, in order.
List<JourneyNode> flattenCurriculum(List<JourneyStage> stages) => [for (final stage in stages) ...stage.nodes];

/// Lays out the path for [plan].
List<JourneyStage> buildCurriculum([HifzPlan plan = const HifzPlan()]) => switch (plan.goal) {
      HifzGoal.juzAmma => buildJuzAmma(),
      HifzGoal.juz => _juzStages(plan.number),
      HifzGoal.surah => _surahStages(plan.number),
      HifzGoal.wholeFromEnd => [for (var juz = 30; juz >= 1; juz--) ..._juzStages(juz)],
      HifzGoal.wholeFromStart => [for (var juz = 1; juz <= 30; juz++) ..._juzStages(juz)],
    };

/// A juz, one stage for each surah in it.
List<JourneyStage> _juzStages(int juz) {
  if (juz == 30) return buildJuzAmma();
  final last = juzStarts[juz].$1;
  return [
    for (var surah = juzStarts[juz - 1].$1; surah <= last; surah++)
      if ([
        for (final n in nodesForSurah(surah))
          if (n.juz == juz) n
      ]
          case final nodes when nodes.isNotEmpty)
        JourneyStage(
          title: nodes.first.surahName,
          subtitle: 'Juz $juz, ayahs ${nodes.first.fromAyah} to ${nodes.last.toAyah}',
          nodes: nodes,
        ),
  ];
}

/// A surah, in stages of about ten lessons.
List<JourneyStage> _surahStages(int surah) {
  const size = 10;
  final nodes = nodesForSurah(surah);
  final stages = <JourneyStage>[];
  for (var i = 0; i < nodes.length; i += size) {
    final part = nodes.sublist(i, i + size > nodes.length ? nodes.length : i + size);
    stages.add(JourneyStage(
      title: nodes.length <= size ? part.first.surahName : 'Part ${i ~/ size + 1}',
      subtitle: 'Ayahs ${part.first.fromAyah} to ${part.last.toAyah}',
      nodes: part,
    ));
  }
  return stages;
}

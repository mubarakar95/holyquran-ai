import '../models/qcf4_models.dart';

/// How many ayahs each surah of Juz Amma holds. These are fixed facts about
/// the mushaf, so they are kept here and the path can be built without
/// waiting for any asset to load.
const Map<int, int> juzAmmaAyahCounts = {
  78: 40, 79: 46, 80: 42, 81: 29, 82: 19, 83: 36, 84: 25, 85: 22, 86: 17,
  87: 19, 88: 26, 89: 30, 90: 20, 91: 15, 92: 21, 93: 11, 94: 8, 95: 8,
  96: 19, 97: 5, 98: 8, 99: 8, 100: 11, 101: 11, 102: 8, 103: 3, 104: 9,
  105: 5, 106: 4, 107: 7, 108: 3, 109: 6, 110: 3, 111: 5, 112: 4, 113: 5,
  114: 6,
};

/// One lesson on the path: a short run of ayahs from a single surah.
class JourneyNode {
  final int surah;
  final int fromAyah;
  final int toAyah;

  const JourneyNode({required this.surah, required this.fromAyah, required this.toAyah});

  /// Stable across rebuilds, so saved progress survives an app update as long
  /// as the ayah grouping stays the same.
  String get id => '$surah:$fromAyah-$toAyah';

  int get ayahCount => toAyah - fromAyah + 1;

  List<String> get verseKeys =>
      [for (var a = fromAyah; a <= toAyah; a++) '$surah:$a'];

  String get surahName => SURAH_NAMES[surah]?.englishName ?? 'Surah $surah';

  /// "An-Nas" when the node is the whole surah, else "An-Naba 1–5".
  String get title {
    final whole = fromAyah == 1 && toAyah == (juzAmmaAyahCounts[surah] ?? toAyah);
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

/// Longer surahs are split so one lesson stays around three minutes.
const _maxAyahsPerNode = 5;

/// A surah up to this length is learned in one go, the way people actually
/// learn the short ones.
const _wholeSurahUpTo = 7;

List<JourneyNode> _nodesFor(int surah) {
  final total = juzAmmaAyahCounts[surah]!;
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

List<JourneyNode> _nodesForRange(Iterable<int> surahs) =>
    [for (final s in surahs) ..._nodesFor(s)];

/// The path runs the way Juz Amma is usually learned: the last surahs first,
/// shortest to longest, working backwards towards An-Naba.
List<JourneyStage> buildCurriculum() => [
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
List<JourneyNode> flattenCurriculum(List<JourneyStage> stages) =>
    [for (final stage in stages) ...stage.nodes];

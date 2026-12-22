import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../../providers/mushtabihat_provider.dart';
import '../../providers/service_providers.dart';
import '../../providers/settings_provider.dart';
import '../common/qalam.dart';

/// The Arabic of one ayah, from its "surah:ayah" key.
final _ayahTextProvider = FutureProvider.autoDispose.family<String?, String>((ref, key) async {
  final parts = key.split(':').map(int.tryParse).toList();
  if (parts.length != 2 || parts[0] == null || parts[1] == null) return null;
  return ref.watch(quranDataServiceProvider).getAyahArabicText(parts[0]!, parts[1]!);
});

class MushtabihatScreen extends ConsumerStatefulWidget {
  const MushtabihatScreen({super.key});

  @override
  ConsumerState<MushtabihatScreen> createState() => _MushtabihatScreenState();
}

class _MushtabihatScreenState extends ConsumerState<MushtabihatScreen> {
  int _activeTab = 0; // 0: Quiz, 1: Saved, 2: Hidden, 3: Discover Search
  int _quizIndex = 0;
  bool _revealed = false;

  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  bool _isSearching = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearch(String query) async {
    if (query.trim().isEmpty) {
      setState(() => _searchResults = []);
      return;
    }
    setState(() => _isSearching = true);
    final results = await ref.read(mushtabihatProvider.notifier).searchQuranText(query);
    setState(() {
      _searchResults = results;
      _isSearching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final mushtState = ref.watch(mushtabihatProvider);
    final settings = ref.watch(settingsProvider);
    final colors = AppColors.fromMode(settings.theme);

    final mushtNotifier = ref.read(mushtabihatProvider.notifier);

    if (mushtState.isLoading) {
      return WashScaffold(
        aura: Aura.orchid,
        colors: colors,
        appBar: AppBar(title: const Text('Similar ayahs')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return WashScaffold(
      aura: Aura.orchid,
      colors: colors,
      appBar: AppBar(
        title: const Text('Similar ayahs'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, 6),
            child: PillSegments<int>(
              colors: colors,
              options: {
                0: 'Quiz',
                1: 'Saved ${mushtState.bookmarks.length}',
                2: 'Hidden ${mushtState.hidden.length}',
                3: 'Discover',
              },
              selected: _activeTab,
              onSelected: _openTab,
            ),
          ),
        ),
      ),
      body: _activeTab == 0
          ? _buildQuizView(context, colors, mushtState, mushtNotifier)
          : _activeTab == 1
              ? _buildSavedView(context, colors, mushtState, mushtNotifier)
              : _activeTab == 2
                  ? _buildHiddenView(context, colors, mushtState, mushtNotifier)
                  : _buildDiscoverView(context, colors),
    );
  }

  void _openTab(int index) => setState(() {
        _activeTab = index;
        if (index == 0) {
          ref.read(mushtabihatProvider.notifier).startQuiz();
          _quizIndex = 0;
          _revealed = false;
        }
      });

  Widget _buildQuizView(
    BuildContext context,
    AppColors colors,
    MushtabihatState state,
    MushtabihatNotifier notifier,
  ) {
    if (state.quizPairs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(
              'Which juz to revise',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: colors.foreground),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Juz ${state.startJuz}', style: TextStyle(fontWeight: FontWeight.w600, color: colors.foreground)),
                RangeSlider(
                  values: RangeValues(state.startJuz.toDouble(), state.endJuz.toDouble()),
                  min: 1,
                  max: 30,
                  divisions: 29,
                  activeColor: colors.pill,
                  onChanged: (vals) {
                    notifier.setJuzRange(vals.start.toInt(), vals.end.toInt());
                  },
                ),
                Text('Juz ${state.endJuz}', style: TextStyle(fontWeight: FontWeight.w600, color: colors.foreground)),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: notifier.startQuiz,
              icon: const Icon(Qalam.play),
              label: const Text('Start the quiz'),
            ),
          ],
        ),
      );
    }

    final currentPair = state.quizPairs[_quizIndex];
    final isBookmarked = state.bookmarks.contains(currentPair.pairKey);

    return Column(
      children: [
        // Top Toolbar (Counter, Bookmark, Hide)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Pair ${_quizIndex + 1} of ${state.quizPairs.length}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: colors.muted),
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: () => notifier.toggleBookmark(currentPair),
                    icon: Icon(
                      isBookmarked ? Qalam.bookmark : Qalam.bookmarkAdd,
                      color: isBookmarked ? colors.foreground : colors.muted,
                    ),
                  ),
                  IconButton(
                    onPressed: () => notifier.toggleHidden(currentPair),
                    icon: const Icon(Qalam.eyeOff),
                    color: colors.muted,
                    tooltip: 'Hide pair',
                  ),
                ],
              ),
            ],
          ),
        ),

        // Verses comparison card
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  // Ayah 1
                  _buildAyahCard(
                    title: 'Ayah ${currentPair.ayah1}',
                    juz: currentPair.juz1,
                    verseKey: currentPair.ayah1,
                    colors: colors,
                  ),

                  const SizedBox(height: AppSpace.gap),

                  // Ayah 2
                  if (_revealed)
                    _buildAyahCard(
                      title: 'Ayah ${currentPair.ayah2}',
                      juz: currentPair.juz2,
                      verseKey: currentPair.ayah2,
                      note: currentPair.note,
                      colors: colors,
                      isRevealed: true,
                    )
                  else
                    AuraCard(
                      aura: Aura.orchid,
                      core: const AuraSpot(y: 78, size: Size.square(56)),
                      padding: const EdgeInsets.fromLTRB(20, 48, 20, 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Icon(Qalam.question, size: 60, color: Colors.white),
                          const SizedBox(height: 48),
                          Text(
                            'Can you recall the similar ayah?',
                            textAlign: TextAlign.center,
                            style: AppText.display(Aura.ink, size: 20),
                          ),
                          const SizedBox(height: 16),
                          Center(
                            child: AuraButton(
                              aura: Aura.orchid,
                              label: 'Show it',
                              icon: Qalam.eye,
                              onPressed: () => setState(() => _revealed = true),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),

        // Next / Previous Buttons
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: _quizIndex > 0
                    ? () {
                        setState(() {
                          _quizIndex--;
                          _revealed = false;
                        });
                      }
                    : null,
                icon: const Icon(Qalam.arrowLeft),
              ),
              IconButton(
                onPressed: _quizIndex + 1 < state.quizPairs.length
                    ? () {
                        setState(() {
                          _quizIndex++;
                          _revealed = false;
                        });
                      }
                    : null,
                icon: const Icon(Qalam.arrowRight),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAyahCard({
    required String title,
    required int juz,
    required String verseKey,
    String? note,
    required AppColors colors,
    bool isRevealed = false,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.glass,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: colors.muted)),
              Text('Juz $juz', style: TextStyle(fontSize: 11, color: colors.muted)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            ref.watch(_ayahTextProvider(verseKey)).valueOrNull ?? '',
            textDirection: TextDirection.rtl,
            style: TextStyle(fontFamily: 'Amiri', fontSize: 26, height: 1.9, color: colors.foreground),
          ),
          if (note != null && note.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: colors.glass,
                borderRadius: BorderRadius.circular(AppRadius.tile),
              ),
              child: Text(
                note,
                style: TextStyle(fontSize: 12, color: colors.muted, fontStyle: FontStyle.italic),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSavedView(
    BuildContext context,
    AppColors colors,
    MushtabihatState state,
    MushtabihatNotifier notifier,
  ) {
    final bookmarkedPairs = state.allPairs.where((p) => state.bookmarks.contains(p.pairKey)).toList();
    if (bookmarkedPairs.isEmpty) {
      return Center(
        child: Text('No bookmarked verse pairs yet', style: TextStyle(color: colors.muted)),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: bookmarkedPairs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, idx) {
        final pair = bookmarkedPairs[idx];
        return ListTile(
          tileColor: colors.glass,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
          title: Text('${pair.ayah1} ↔ ${pair.ayah2}', style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text('Category: ${pair.category} • Juz ${pair.juz1} & ${pair.juz2}'),
          trailing: IconButton(
            icon: const Icon(Qalam.bookmarkOff, color: Colors.red),
            onPressed: () => notifier.toggleBookmark(pair),
          ),
        );
      },
    );
  }

  Widget _buildHiddenView(
    BuildContext context,
    AppColors colors,
    MushtabihatState state,
    MushtabihatNotifier notifier,
  ) {
    final hiddenPairs = state.allPairs.where((p) => state.hidden.contains(p.pairKey)).toList();
    if (hiddenPairs.isEmpty) {
      return Center(
        child: Text('No hidden pairs', style: TextStyle(color: colors.muted)),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: hiddenPairs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, idx) {
        final pair = hiddenPairs[idx];
        return ListTile(
          tileColor: colors.glass,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
          title: Text('${pair.ayah1} ↔ ${pair.ayah2}'),
          trailing: TextButton(
            onPressed: () => notifier.toggleHidden(pair),
            child: const Text('Unhide'),
          ),
        );
      },
    );
  }

  Widget _buildDiscoverView(BuildContext context, AppColors colors) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _searchController,
            textDirection: TextDirection.rtl,
            decoration: InputDecoration(
              hintText: 'Search Arabic phrase (e.g. إِنَّ الَّذِينَ كَفَرُوا)',
              hintTextDirection: TextDirection.rtl,
              prefixIcon: const Icon(Qalam.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
            ),
            onSubmitted: _onSearch,
          ),
        ),
        if (_isSearching)
          const Center(child: CircularProgressIndicator())
        else
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _searchResults.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, idx) {
                final item = _searchResults[idx];
                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.glass,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Ayah ${item['verseKey']}',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: colors.muted),
                      ),
                      const SizedBox(height: 6),
                      Directionality(
                        textDirection: TextDirection.rtl,
                        child: Text(
                          item['text'],
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 18,
                            color: colors.foreground,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

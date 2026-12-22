import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../../core/models/quran_types.dart';
import '../../core/models/meaning_language.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/audio_player_provider.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../common/qalam.dart';
import '../explore/ayah_card.dart';

class WordGroup {
  final List<String> arabicWords;
  final String? meaning;
  final List<int> wordIndices;

  const WordGroup({
    required this.arabicWords,
    this.meaning,
    required this.wordIndices,
  });
}

final RegExp _quranAnnotationRegex = RegExp(r'^[\u0656-\u065C\u06D6-\u06ED]+$');

final RegExp _arabicMarks = RegExp(r'[ـً-ٰٟۖ-ۭ﻿]');
const List<String> _basmalaLetters = ['بسم', 'الله', 'الرحمن', 'الرحيم'];

/// The page text puts the Basmala in front of ayah 1, but the word meanings
/// (and the mushaf word positions) start at the ayah itself. Returns the text
/// without it. In Al-Fatiha the Basmala is ayah 1, so it stays.
String textWithoutBasmala(String text, String verseKey) {
  final parts = verseKey.split(':');
  if (parts.length != 2 || parts[1] != '1' || parts[0] == '1' || parts[0] == '9') {
    return text;
  }
  final tokens = text.trim().split(RegExp(r'\s+'));
  if (tokens.length <= _basmalaLetters.length) return text;
  for (int i = 0; i < _basmalaLetters.length; i++) {
    final letters = tokens[i].replaceAll(_arabicMarks, '').replaceAll('ٱ', 'ا');
    if (letters != _basmalaLetters[i]) return text;
  }
  return tokens.sublist(_basmalaLetters.length).join(' ');
}

List<WordGroup> groupAyahWords(String arabicText, List<String> meanings) {
  final tokens = arabicText.trim().split(RegExp(r'\s+'));
  final groups = <WordGroup>[];
  int meaningIdx = 0;

  for (int tokenIdx = 0; tokenIdx < tokens.length; tokenIdx++) {
    final token = tokens[tokenIdx];
    if (_quranAnnotationRegex.hasMatch(token)) {
      if (groups.isNotEmpty) {
        final last = groups.last;
        groups[groups.length - 1] = WordGroup(
          arabicWords: [...last.arabicWords, token],
          meaning: last.meaning,
          wordIndices: [...last.wordIndices, tokenIdx],
        );
      } else {
        groups.add(WordGroup(
          arabicWords: [token],
          meaning: null,
          wordIndices: [tokenIdx],
        ));
      }
      continue;
    }

    final meaning = meaningIdx < meanings.length ? meanings[meaningIdx] : null;
    meaningIdx++;

    if (meaning != null && meaning.isNotEmpty) {
      groups.add(WordGroup(
        arabicWords: [token],
        meaning: meaning,
        wordIndices: [tokenIdx],
      ));
    } else {
      if (groups.isNotEmpty) {
        final last = groups.last;
        groups[groups.length - 1] = WordGroup(
          arabicWords: [...last.arabicWords, token],
          meaning: last.meaning,
          wordIndices: [...last.wordIndices, tokenIdx],
        );
      } else {
        groups.add(WordGroup(
          arabicWords: [token],
          meaning: null,
          wordIndices: [tokenIdx],
        ));
      }
    }
  }

  return groups;
}

class SwipeWBWView extends ConsumerStatefulWidget {
  final int currentPage;

  const SwipeWBWView({
    super.key,
    required this.currentPage,
  });

  @override
  ConsumerState<SwipeWBWView> createState() => _SwipeWBWViewState();
}

class _SwipeWBWViewState extends ConsumerState<SwipeWBWView> {
  late PageController _pageController;
  int _currentAyahIndex = 0;
  final FlutterTts _flutterTts = FlutterTts();
  bool _minimapPinned = false;
  bool _minimapVisible = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
    _initTts();
  }

  Future<void> _initTts() async {
    try {
      await _flutterTts.setSpeechRate(0.85);
      await _flutterTts.setVolume(1.0);
    } catch (_) {}
  }

  @override
  void didUpdateWidget(covariant SwipeWBWView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentPage != widget.currentPage) {
      _currentAyahIndex = 0;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _flutterTts.stop();
    super.dispose();
  }

  Future<void> _speakMeaning(String text, MeaningLanguage language) async {
    if (text.trim().isEmpty) return;
    try {
      await _flutterTts.setLanguage(language.voice);
      await _flutterTts.stop();
      await _flutterTts.speak(text);
    } catch (_) {}
  }

  void _showMinimapTemporarily() {
    setState(() => _minimapVisible = true);
    if (!_minimapPinned) {
      Future.delayed(const Duration(seconds: 5), () {
        if (mounted && !_minimapPinned) {
          setState(() => _minimapVisible = false);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final colors = AppColors.fromMode(settings.theme);
    final quranState = ref.watch(quranPageProvider);

    final uthmaniAsync = ref.watch(uthmaniPageProvider(widget.currentPage));
    final qvpAsync = ref.watch(qvpPageProvider(widget.currentPage));
    final wbwAsync = ref.watch(wbwDataProvider(widget.currentPage));
    final translationAsync = ref.watch(translationPageProvider(widget.currentPage));

    final pageData = uthmaniAsync.value;
    final ayahs = pageData?.ayahs ?? [];
    final wbwMap = wbwAsync.value ?? {};
    final translationMap = translationAsync.value ?? {};
    final qvpPage = qvpAsync.value;

    if (ayahs.isEmpty) {
      return Center(
        child: CircularProgressIndicator(color: colors.accent),
      );
    }

    final currentAyah = ayahs[_currentAyahIndex.clamp(0, ayahs.length - 1)];
    final verseKey = currentAyah.verseKey;

    // Calculate line span for minimap
    final activeLines = <int>{};
    if (qvpPage != null) {
      for (final w in qvpPage.words) {
        if (w.verseKey == verseKey) {
          activeLines.add(w.lineIndex);
        }
      }
    }

    return Stack(
      children: [
        Column(
          children: [
            // 1. The ayah, and the ones beside it
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
              child: Row(
                children: [
                  _round(colors, Qalam.chevronLeft, 'Previous ayah', _currentAyahIndex > 0 ? () => _turn(-1) : null),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          'Ayah ${currentAyah.numberInSurah}',
                          style: AppText.title(colors.foreground, size: 19),
                        ),
                        Text(
                          '${_currentAyahIndex + 1} of ${ayahs.length} on this page',
                          style: TextStyle(fontSize: 13, color: colors.foreground.withValues(alpha: 0.75)),
                        ),
                      ],
                    ),
                  ),
                  _round(colors, Qalam.chevronRight, 'Next ayah',
                      _currentAyahIndex < ayahs.length - 1 ? () => _turn(1) : null),
                ],
              ),
            ),

            // 2. Swipeable Ayahs Viewport
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: ayahs.length,
                onPageChanged: (idx) {
                  setState(() => _currentAyahIndex = idx);
                  final a = ayahs[idx];
                  ref.read(quranPageProvider.notifier).setHighlightVerseKey(a.verseKey);
                  _showMinimapTemporarily();
                },
                itemBuilder: (context, idx) {
                  final a = ayahs[idx];
                  final vk = a.verseKey;
                  final meanings = wbwMap[vk] ?? [];
                  final fullTranslation = translationMap[vk] ?? '';
                  final groups = groupAyahWords(textWithoutBasmala(a.text, vk), meanings);

                  return _buildAyahCard(
                    context,
                    ayah: a,
                    groups: groups,
                    fullTranslation: fullTranslation,
                    colors: colors,
                    settings: settings,
                    quranState: quranState,
                  );
                },
              ),
            ),

            // 3. Where this ayah is on the page
            Padding(
              padding: const EdgeInsets.fromLTRB(58, 7, 58, 7),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < ayahs.length; i++)
                      Semantics(
                        button: true,
                        label: 'Ayah ${ayahs[i].numberInSurah}',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _turn(i - _currentAyahIndex),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutBack,
                              width: i == _currentAyahIndex ? 22 : 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: i == _currentAyahIndex
                                    ? auraOfSurah(currentAyah.surah.number).mid
                                    : colors.foreground.withValues(alpha: 0.28),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),

        // 4. Interactive 15-Line Mushaf Minimap
        if (_minimapPinned || _minimapVisible)
          Positioned(
            right: 14,
            bottom: 74,
            child: GlassPanel(
              colors: colors,
              radius: 16,
              padding: const EdgeInsets.all(9),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'P${widget.currentPage}',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: colors.muted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...List.generate(15, (lineIdx) {
                    final isActive = activeLines.contains(lineIdx);
                    return Container(
                      margin: const EdgeInsets.symmetric(vertical: 1.5),
                      width: 32,
                      height: 3,
                      decoration: BoxDecoration(
                        color: isActive
                            ? auraOfSurah(currentAyah.surah.number).mid
                            : colors.foreground.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(1.5),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),

        // Minimap Pin Button
        Positioned(
          right: 14,
          bottom: 0,
          child: _round(
              colors,
              _minimapPinned ? Qalam.pinned : Qalam.pin,
              _minimapPinned ? 'Put the small page away' : 'Keep the small page in sight',
              () => setState(() => _minimapPinned = !_minimapPinned),
              size: 38),
        ),
      ],
    );
  }

  void _turn(int by) {
    _pageController.animateToPage(
      _currentAyahIndex + by,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeInOutCubic,
    );
    _showMinimapTemporarily();
  }

  Widget _round(AppColors colors, IconData icon, String tooltip, VoidCallback? onPressed, {double size = 44}) =>
      SizedBox.square(
        dimension: size,
        child: GlassPanel(
          colors: colors,
          padding: EdgeInsets.zero,
          child: IconButton(
            padding: EdgeInsets.zero,
            tooltip: tooltip,
            onPressed: onPressed,
            icon:
                Icon(icon, size: size * 0.44, color: colors.foreground.withValues(alpha: onPressed == null ? 0.3 : 1)),
          ),
        ),
      );

  Widget _buildAyahCard(
    BuildContext context, {
    required AyahInfo ayah,
    required List<WordGroup> groups,
    required String fullTranslation,
    required AppColors colors,
    required SettingsState settings,
    required QuranPageState quranState,
  }) {
    final vk = ayah.verseKey;
    final hlVerse = quranState.highlightVerseKey;
    final hlWord = quranState.highlightWord;
    final aura = auraOfSurah(ayah.surah.number);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Full Ayah Translation Card at top
        if (fullTranslation.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: AppCard(
              colors: colors,
              padding: const EdgeInsets.fromLTRB(18, 8, 10, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Meaning', style: AppText.eyebrow(colors.foreground.withValues(alpha: 0.75))),
                      IconButton(
                        icon: const Icon(Qalam.sound, size: 18),
                        tooltip: 'Listen to translation',
                        color: colors.foreground,
                        onPressed: () => _speakMeaning(fullTranslation, settings.language),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    fullTranslation,
                    textDirection: settings.language.rightToLeft ? TextDirection.rtl : TextDirection.ltr,
                    style: TextStyle(
                      fontSize: 16 * (settings.mlFontSize / 100.0),
                      height: 1.5,
                      fontWeight: FontWeight.w500,
                      color: colors.foreground,
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Word-by-Word Breakdown Rows
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 10, 6, 0),
          child: Text('Word by word',
              style: AppText.eyebrow(colors.foreground.withValues(alpha: 0.75)).copyWith(fontSize: 13)),
        ),
        const SizedBox(height: 8),

        ...groups.map((grp) {
          final isGrpActive = hlVerse == vk &&
              hlWord != null &&
              hlWord.verseKey == vk &&
              ((hlWord.wordIndices != null && hlWord.wordIndices!.any((idx) => grp.wordIndices.contains(idx))) ||
                  grp.wordIndices.contains(hlWord.wordIndex));
          final ink = isGrpActive ? Aura.ink : colors.foreground;

          return GestureDetector(
            onDoubleTap: () {
              final firstIdx = grp.wordIndices.isNotEmpty ? grp.wordIndices.first : 0;
              ref.read(audioPlayerProvider.notifier).seekToWord(vk, firstIdx);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              foregroundDecoration: isGrpActive
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: aura.mid.withValues(alpha: 0.6), width: 1.2),
                    )
                  : null,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: LinearGradient(
                  colors: isGrpActive ? [aura.shift, aura.edge] : [colors.glass, colors.glass],
                ),
              ),
              child: Row(
                children: [
                  // Meaning + Speaker Button
                  Expanded(
                    flex: 5,
                    child: Row(
                      children: [
                        if (grp.meaning != null && grp.meaning!.isNotEmpty)
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                            icon: Icon(
                              Qalam.sound,
                              size: 16,
                              color: ink,
                            ),
                            tooltip: 'Hear the meaning',
                            onPressed: () => _speakMeaning(grp.meaning!, settings.language.wordLanguage),
                          ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            grp.meaning ?? '',
                            style: TextStyle(
                              fontSize: 15 * (settings.mlFontSize / 100.0),
                              fontWeight: FontWeight.w500,
                              color: ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Column divider
                  Container(
                    width: 1,
                    height: 24,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    color: ink.withValues(alpha: 0.16),
                  ),

                  // Arabic Word(s) in RTL
                  Expanded(
                    flex: 5,
                    child: Text(
                      grp.arabicWords.join(' '),
                      textAlign: TextAlign.right,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 24 * (settings.arFontSize / 100.0),
                        height: 1.7,
                        color: ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

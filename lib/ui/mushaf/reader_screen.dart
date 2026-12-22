import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/qcf4_models.dart';
import '../../core/models/recitation.dart';
import '../../core/models/surah_pages.dart';
import '../../core/models/quran_types.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_tab_provider.dart';
import '../../providers/audio_player_provider.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/reading_progress_provider.dart';
import '../../providers/recite_provider.dart';
import '../../providers/tajweed_provider.dart';
import '../../providers/service_providers.dart';
import '../../providers/settings_provider.dart';
import '../audio/audio_player_widget.dart';
import '../common/app_ui.dart';
import '../explore/surah_browser.dart';
import '../recite/recite_panel.dart';
import 'book_page.dart';
import 'mushaf_page_side_icon.dart';
import 'mushaf_page_view.dart';
import 'page_flip_book_widget.dart';
import 'page_turner.dart';
import 'reader_settings_sheet.dart';
import 'swipe_wbw_view.dart';

/// How long a page stays open before it counts towards today's goal.
const _readingTime = Duration(seconds: 8);

/// How long the tab bar stays after arriving before it leaves the page alone.
const _barsLinger = Duration(seconds: 3);

const _headerHeight = 62.0;
const _toolbarHeight = 56.0;

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key});

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> with WidgetsBindingObserver {
  Timer? _readTimer;
  Timer? _barsTimer;
  int? _timedPage;
  late final ReciteController _recite;

  @override
  void initState() {
    super.initState();
    _recite = ref.read(reciteProvider.notifier);
    WidgetsBinding.instance.addObserver(this);
    _barsTimer = Timer(_barsLinger, () => _setBarsHidden(true));
    WidgetsBinding.instance.addPostFrameCallback((_) => _takeUpIntent());
  }

  /// Begins what another screen sent the reader here to do.
  Future<void> _takeUpIntent() async {
    if (!mounted) return;
    final intent = ref.read(readerIntentProvider);
    if (intent == null) return;
    ref.read(readerIntentProvider.notifier).state = null;
    final verseKey = intent.verseKey;
    if (verseKey != null) {
      final target = (await ref.read(quranDataServiceProvider).loadVersePageMap())[verseKey];
      if (!mounted) return;
      final quran = ref.read(quranPageProvider.notifier);
      final from = ref.read(quranPageProvider).currentPage;
      if (target != null && target != from) {
        ref.read(readingPlaceProvider.notifier).keep(from);
        quran.goToPage(target);
      }
      quran.setHighlightVerseKey(verseKey);
    }
    final page = ref.read(quranPageProvider).currentPage;
    switch (intent.task) {
      case ReaderTask.reciteHidden:
        if (!ref.read(reciteProvider).hideText) _recite.toggleHideText();
        await _startReciting(page);
      case ReaderTask.listenRepeat:
        ref.read(audioPlayerProvider.notifier).setRepeatMode(QuranRepeatMode.ayah);
        await _listen(page);
      case ReaderTask.listen:
        // Plain listening reads on, even if the last drill repeated one ayah.
        if (ref.read(audioPlayerProvider).repeatMode == QuranRepeatMode.ayah) {
          ref.read(audioPlayerProvider.notifier).setRepeatMode(QuranRepeatMode.none);
        }
        await _listen(page);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The microphone never stays open behind another app.
    if (state == AppLifecycleState.paused) _recite.stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _readTimer?.cancel();
    _barsTimer?.cancel();
    final recite = _recite;
    // Providers can't change while the tree is being taken down.
    Future.microtask(() {
      if (recite.mounted) recite.close();
    });
    super.dispose();
  }

  void _setBarsHidden(bool hidden) {
    _barsTimer?.cancel();
    if (mounted) ref.read(quranPageProvider.notifier).setFullScreen(hidden);
  }

  void _timePage(int page, bool twoPages) {
    if (page == _timedPage) return;
    _timedPage = page;
    _readTimer?.cancel();
    _readTimer = Timer(_readingTime, () {
      if (!mounted) return;
      final progress = ref.read(readingProgressProvider.notifier);
      progress.markRead(page);
      if (twoPages && page < 604) progress.markRead(page + 1);
    });
  }

  void _openSettings() {
    _barsTimer?.cancel();
    ref.read(quranPageProvider.notifier).setSelectedWord(null);
    showReaderSettings(context);
  }

  void _openPicker() {
    _barsTimer?.cancel();
    ref.read(quranPageProvider.notifier).setSelectedWord(null);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => FractionallySizedBox(
        heightFactor: 0.85,
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
          child: SurahBrowser(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            onOpenPage: (page) {
              Navigator.of(sheet).pop();
              ref.read(quranPageProvider.notifier).goToPage(page);
            },
          ),
        ),
      ),
    );
  }

  /// The highlighted ayah if it is on the open page, else the page's first.
  Future<({int surah, int ayah})?> _startingAyah(int page) async {
    final data = await ref.read(qvpPageProvider(page).future);
    if (!mounted || data.ayahs.isEmpty) return null;
    final onPage = [for (final a in data.ayahs) '${a.surah}:${a.ayah}'];
    final marked = ref.read(quranPageProvider).highlightVerseKey ??
        ref.read(audioPlayerProvider).currentVerseKey;
    final parts = (onPage.contains(marked) ? marked! : onPage.first).split(':');
    return (surah: int.parse(parts[0]), ayah: int.parse(parts[1]));
  }

  Future<void> _listen(int page) async {
    _recite.close();
    ref.read(listeningProvider.notifier).state = true;
    final at = await _startingAyah(page);
    if (at == null || !mounted) return;
    final key = '${at.surah}:${at.ayah}';
    ref.read(quranPageProvider.notifier).setHighlightVerseKey(key);
    await ref.read(audioPlayerProvider.notifier).playAyah(key);
  }

  void _stopListening() {
    ref.read(listeningProvider.notifier).state = false;
    ref.read(audioPlayerProvider.notifier).stop();
  }

  Future<void> _startReciting(int page) async {
    _stopListening();
    final at = await _startingAyah(page);
    final pages = await ref.read(quranDataServiceProvider).loadVersePageMap();
    if (at == null || !mounted) return;
    final lastAyah = pages.keys
        .where((k) => k.startsWith('${at.surah}:'))
        .map((k) => int.parse(k.split(':')[1]))
        .reduce((a, b) => a > b ? a : b);
    final quran = ref.read(quranPageProvider.notifier);
    quran.setSelectedWord(null);
    quran.setHighlightVerseKey(null);
    _setBarsHidden(true);
    await _recite.start(
      surah: at.surah,
      fromAyah: at.ayah,
      toAyah: lastAyah,
      tajweed: await ref.read(tajweedProvider.notifier).shouldRun(),
    );
  }

  /// Opens the page holding a word.
  Future<void> _showWord(WordRef word) async {
    final pages = await ref.read(quranDataServiceProvider).loadVersePageMap();
    final target = pages[word.verseKey];
    if (target == null || !mounted) return;
    final state = ref.read(quranPageProvider);
    final shown = state.twoPageMode ? [state.currentPage, state.currentPage + 1] : [state.currentPage];
    if (!shown.contains(target)) ref.read(quranPageProvider.notifier).goToPage(target);
  }

  void _review(AppColors colors) {
    showReciteReview(context, colors, ref.read(readerRecitationProvider).mistakes.values.toList(), onOpen: _showWord);
  }

  @override
  Widget build(BuildContext context) {
    final page = ref.watch(quranPageProvider.select((s) => s.currentPage));
    final hideBars = ref.watch(quranPageProvider.select((s) => s.isFullScreen));
    final swipeWords = ref.watch(quranPageProvider.select((s) => s.showSwipeWBW));
    final twoPages = ref.watch(quranPageProvider.select((s) => s.twoPageMode));
    final translationList = ref.watch(
        quranPageProvider.select((s) => s.showTranslation && !s.showWordByWord));
    final theme = ref.watch(settingsProvider.select((s) => s.theme));
    final colors = AppColors.fromMode(theme);
    final listening = ref.watch(listeningProvider);
    final reciting = ref.watch(readerRecitationProvider.select((s) => s.status != ReciteStatus.off));
    // The device's own insets, and those plus the tab bar.
    final device = MediaQuery.viewPaddingOf(context);
    final padding = MediaQuery.paddingOf(context);

    _timePage(page, twoPages);

    // Turning the page means the reader is reading: get out of the way.
    ref.listen(quranPageProvider.select((s) => s.currentPage), (_, __) => _setBarsHidden(true));
    // Follow the reciter onto the next page.
    ref.listen(readerRecitationProvider.select((s) => s.current), (_, word) {
      if (word != null) _showWord(word);
    });
    ref.listen(readerRecitationProvider.select((s) => s.status), (_, status) {
      if (status == ReciteStatus.done && ref.read(readerRecitationProvider).mistakes.isNotEmpty) _review(colors);
    });

    final panel = listening || reciting;
    final hidden = hideBars && !swipeWords;
    final turns = !swipeWords && !translationList;

    final Widget pages = swipeWords
        ? SwipeWBWView(currentPage: page)
        : translationList
            ? MushafPageView(pageNumber: page)
            : PageTurner(
                key: ValueKey(twoPages),
                page: page,
                step: twoPages ? 2 : 1,
                lastPage: twoPages ? 603 : 604,
                background: colors.background,
                paper: switch (theme) {
                  AppThemeMode.light => const Color(0xFFF4F2EC),
                  AppThemeMode.creme => const Color(0xFFEFE5CC),
                  AppThemeMode.dark => const Color(0xFF1C1C22),
                },
                canDrag: () => !ref.read(pageTurnLockProvider),
                onTurned: (next) => ref.read(quranPageProvider.notifier).goToPage(next),
                builder: (number) => twoPages
                    ? PageFlipBookWidget(currentPage: number, turnsOnSwipe: false)
                    : BookPage(
                        pageNumber: number,
                        themeMode: theme,
                        child: MushafPageView(pageNumber: number, turnsOnSwipe: false),
                      ),
              );

    // Keep the neighbours ready so a turn never shows a blank leaf.
    if (turns) {
      final step = twoPages ? 2 : 1;
      for (final near in [page - step, page + step]) {
        if (near >= 1 && near <= 604) ref.watch(qvpPageProvider(near));
      }
    }

    final top = device.top + 4;
    final bottom = panel ? 0.0 : device.bottom;
    // The tab bar, when it is on show, sits under the Recite bar. With it gone the
    // bar keeps a clear gap above the screen edge, even without a home indicator.
    final tabBar = padding.bottom - device.bottom;
    final toolbarBottom = hidden ? math.max(device.bottom, 20.0) + 8 : padding.bottom + 4;

    return ColoredBox(
      color: colors.background,
      child: Column(
        children: [
          Expanded(
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: Padding(
                    padding: EdgeInsets.only(top: top, bottom: bottom),
                    child: turns
                        // The page keeps its full size; the bars float over its margins.
                        ? pages
                        // Lists make room for the bars instead, and show the tab bar
                        // again when you scroll back up.
                        : NotificationListener<UserScrollNotification>(
                            onNotification: (n) {
                              if (n.metrics.axis != Axis.vertical) return false;
                              if (n.direction == ScrollDirection.reverse) _setBarsHidden(true);
                              if (n.direction == ScrollDirection.forward) _setBarsHidden(false);
                              return false;
                            },
                            child: AnimatedPadding(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                              padding: EdgeInsets.only(
                                top: reciting ? 0 : _headerHeight,
                                bottom: panel ? 0 : _toolbarHeight + 6 + (hidden ? 0 : tabBar),
                              ),
                              child: pages,
                            ),
                          ),
                  ),
                ),
                // The top bar steps out of the way while you recite.
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  top: reciting ? -(_headerHeight + device.top + 24) : device.top + 4,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(ignoring: reciting, child: _header(page, colors)),
                ),
                if (!panel)
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    left: 0,
                    right: 0,
                    bottom: toolbarBottom,
                    child: Center(child: _toolbar(page, colors)),
                  ),
              ],
            ),
          ),
          if (listening) ...[
            const SizedBox(height: 6),
            AudioPlayerWidget(onStop: _stopListening),
          ] else if (reciting) ...[
            const SizedBox(height: 6),
            RecitePanel(
              colors: colors,
              onAgain: () => _startReciting(page),
              onReview: () => _review(colors),
            ),
          ],
          if (panel) SizedBox(height: padding.bottom + 10),
        ],
      ),
    );
  }

  Widget _header(int page, AppColors colors) {
    final surah = SURAH_NAMES[surahForPage(page)]!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GlassPanel(
        colors: colors,
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: _openPicker,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(surah.englishName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textScaler: TextScaler.noScaling,
                                style: AppText.title(colors.foreground, size: 17)),
                          ),
                          Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: colors.muted),
                        ],
                      ),
                      Text('Juz ${juzForPage(page)}',
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(fontSize: 12, color: colors.muted)),
                    ],
                  ),
                ),
                MushafPageSideIcon(
                  pageNumber: page,
                  width: 22,
                  height: 16,
                  activeColor: colors.accent,
                  inactiveColor: colors.muted.withValues(alpha: 0.35),
                ),
                const SizedBox(width: 10),
                Text(
                  '$page',
                  style: AppText.title(colors.foreground, size: 17)
                      .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _toolbar(int page, AppColors colors) {
    return GlassPanel(
      colors: colors,
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Find a surah or page',
            onPressed: _openPicker,
            icon: Icon(Icons.search_rounded, color: colors.foreground),
          ),
          IconButton(
            tooltip: 'Reading options',
            onPressed: _openSettings,
            icon: Icon(Icons.tune_rounded, color: colors.foreground),
          ),
          IconButton(
            tooltip: 'Listen',
            onPressed: () => _listen(page),
            icon: Icon(Icons.headphones_rounded, color: colors.foreground),
          ),
          const SizedBox(width: 6),
          FilledButton.icon(
            onPressed: () => _startReciting(page),
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: colors.isDark ? Colors.black : Colors.white,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.mic_rounded, size: 20),
            label: const Text('Recite', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

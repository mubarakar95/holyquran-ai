import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/qcf4_models.dart';
import '../../core/models/quran_dressing_catalog.dart';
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
import '../../providers/ribbon_provider.dart';
import '../../providers/service_providers.dart';
import '../../providers/settings_provider.dart';
import '../audio/player_controls.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../common/light.dart';
import '../common/qalam.dart';
import '../explore/ayah_card.dart';
import '../explore/surah_browser.dart';
import '../recite/recite_panel.dart';
import '../shell/demo_frame.dart';
import 'book_page.dart';
import 'mushaf_page_view.dart';
import 'page_ayahs.dart';
import 'page_dial.dart';
import 'page_flip_book_widget.dart';
import 'page_turner.dart';
import 'reader_settings_sheet.dart';
import 'swipe_wbw_view.dart';

/// How long a page stays open before it counts towards today's goal.
const _readingTime = Duration(seconds: 8);

/// How long the tab bar stays after arriving before it leaves the page alone.
const _barsLinger = Duration(seconds: 3);

const _topHeight = 50.0;
const _dockHeight = 64.0;

/// What the leaf needs beyond its frame: see [MadaniFrameWidget].
double _leafHeight(double width, double frameAspect) {
  final frame = (width - BookPage.padding.horizontal) / frameAspect;
  var height = frame;
  for (var i = 0; i < 3; i++) {
    height = frame + 4 + (height * 0.028).clamp(18.0, 24.0) + (height * 0.026).clamp(16.0, 22.0);
  }
  return height + BookPage.padding.vertical;
}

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

  /// The page the dial is running over.
  final _peek = ValueNotifier<int?>(null);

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
    _peek.dispose();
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

  void _toggleRibbon(int page) {
    final ribbon = ref.read(ribbonProvider.notifier);
    final was = ref.read(ribbonProvider);
    HapticFeedback.lightImpact();
    ribbon.lay(was == page ? null : page);
    final bars = ScaffoldMessenger.maybeOf(context)?..hideCurrentSnackBar();
    // Moving it loses the old place, so there is a way back.
    if (was == null || was == page) return;
    bars?.showSnackBar(SnackBar(
      content: Text('Ribbon moved here from page $was'),
      action: SnackBarAction(label: 'Undo', onPressed: () => ribbon.lay(was)),
    ));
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
            header: [
              if (ref.read(ribbonProvider) case final ribbon?)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.gap),
                  child: _RibbonRow(
                    page: ribbon,
                    onTap: () {
                      Navigator.of(sheet).pop();
                      ref.read(quranPageProvider.notifier).goToPage(ribbon);
                    },
                  ),
                ),
            ],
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
    final marked = ref.read(quranPageProvider).highlightVerseKey ?? ref.read(audioPlayerProvider).currentVerseKey;
    final parts = (onPage.contains(marked) ? marked! : onPage.first).split(':');
    return (surah: int.parse(parts[0]), ayah: int.parse(parts[1]));
  }

  Future<void> _listen(int page) async {
    _recite.close();
    ref.read(quranPageProvider.notifier).setSelectedWord(null);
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
    final view = ref.watch(quranPageProvider.select((s) => s.view));
    final twoPages = ref.watch(quranPageProvider.select((s) => s.twoPageMode));
    final theme = ref.watch(settingsProvider.select((s) => s.theme));
    final frame = ref.watch(settingsProvider.select((s) => s.frameDress));
    final colors = AppColors.fromMode(theme);
    final listening = ref.watch(listeningProvider);
    final reciting = ref.watch(readerRecitationProvider.select((s) => s.status != ReciteStatus.off));
    final aura = auraOfSurah(surahForPage(page));
    // The device's own insets, from the window: the tab bar takes the lower one
    // out of the page's, and the page would move when it goes. Then those plus
    // the tab bar.
    final device = deviceInsets(context);
    final padding = MediaQuery.paddingOf(context);

    _timePage(page, twoPages);

    // Turning the page means the reader is reading: get out of the way.
    ref.listen(quranPageProvider.select((s) => s.currentPage), (_, __) => _setBarsHidden(true));
    // Asked for from the ayah sheet, over the open page.
    ref.listen(readerIntentProvider, (_, intent) {
      if (intent != null) _takeUpIntent();
    });
    // Follow the reciter onto the next page.
    ref.listen(readerRecitationProvider.select((s) => s.current), (_, word) {
      if (word != null) _showWord(word);
    });
    ref.listen(readerRecitationProvider.select((s) => s.status), (_, status) {
      if (status == ReciteStatus.done && ref.read(readerRecitationProvider).mistakes.isNotEmpty) _review(colors);
    });

    final panel = listening || reciting;
    final book = view == ReaderView.page || view == ReaderView.words;
    final hidden = hideBars && view != ReaderView.cards;

    // Keep the neighbours ready so a turn never shows a blank leaf.
    if (book) {
      final step = twoPages ? 2 : 1;
      for (final near in [page - step, page + step]) {
        if (near >= 1 && near <= 604) ref.watch(qvpPageProvider(near));
      }
    }

    // Where the bar stands when the tab bar is away. The player is taller, and
    // reaches down for it.
    final rest = math.max(device.bottom, 18.0) + 2;
    final foot = panel ? math.max(16.0, rest - 14) : (hidden ? rest : padding.bottom + 4);
    final top = device.top + 4 + _topHeight + 8;

    return PageWash(
      colors: colors,
      aura: aura,
      still: true,
      child: LayoutBuilder(builder: (context, box) {
        // The page keeps clear of the bars where the screen is long enough, as
        // it is on most phones. Otherwise it takes the whole screen, and they
        // come and go with a tap.
        final width = box.maxWidth - 2;
        final aspect = QuranDressingCatalog.getFrameMeta(frame).aspectRatio;
        final leaves = twoPages ? 2 : 1;
        final needs = _leafHeight((width - BookBody.side * 2) / leaves, aspect) + BookBody.foot;
        final between = box.maxHeight - top - rest - _dockHeight - 8;
        final crowded = needs * 0.92 > between;
        final area = crowded
            ? Rect.fromLTRB(0, device.top + 2, box.maxWidth, box.maxHeight - math.max(device.bottom, 6))
            : Rect.fromLTWH(0, top, box.maxWidth, between);
        final height = math.min(needs, area.height);
        final away = reciting || (crowded && hidden && book);

        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            if (book) ...[
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: ref.read(quranPageProvider.notifier).toggleFullScreen,
                ),
              ),
              Positioned.fromRect(
                rect: Rect.fromCenter(center: area.center, width: width * math.min(1, height / needs), height: height),
                child: _Arrive(child: _book(page, twoPages, theme, aura)),
              ),
            ] else
              // Lists make room for the bars, and show the tab bar again when you
              // scroll back up.
              Positioned.fill(
                child: NotificationListener<UserScrollNotification>(
                  onNotification: (n) {
                    if (n.metrics.axis != Axis.vertical) return false;
                    if (n.direction == ScrollDirection.reverse) _setBarsHidden(true);
                    if (n.direction == ScrollDirection.forward) _setBarsHidden(false);
                    return false;
                  },
                  child: view == ReaderView.ayahs
                      ? PageAyahs(
                          page: page,
                          colors: colors,
                          padding: EdgeInsets.fromLTRB(AppSpace.gutter, top + 6, AppSpace.gutter, rest + 110),
                        )
                      : Padding(
                          padding: EdgeInsets.only(top: top, bottom: foot + _dockHeight + (panel ? 26 : 6)),
                          child: SwipeWBWView(currentPage: page),
                        ),
                ),
              ),
            // The top bar steps out of the way while you recite.
            AnimatedPositioned(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              top: away ? -(_topHeight + 30) : device.top + 4,
              left: 12,
              right: 12,
              height: _topHeight,
              child: IgnorePointer(
                ignoring: away,
                child: ExcludeSemantics(
                  excluding: away,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: _topBar(page, colors, aura),
                    ),
                  ),
                ),
              ),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              left: 12,
              right: 12,
              bottom: crowded && hidden && book && !panel ? -(_dockHeight + 40) : foot,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Peek(page: _peek, colors: colors),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: _dock(page, colors, aura, listening, reciting),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _book(int page, bool twoPages, AppThemeMode theme, Aura aura) {
    final ribbon = ref.watch(ribbonProvider);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: BookBody(
              page: page,
              spread: twoPages,
              themeMode: theme,
              aura: aura,
              child: PageTurner(
                key: ValueKey(twoPages),
                page: page,
                step: twoPages ? 2 : 1,
                lastPage: twoPages ? 603 : 604,
                // Each leaf brings its own paper, with round corners.
                background: Colors.transparent,
                paper: paperBackOf(theme),
                canDrag: () => !ref.read(pageTurnLockProvider),
                onTurned: (next) => ref.read(quranPageProvider.notifier).goToPage(next),
                builder: (number) => twoPages
                    ? PageFlipBookWidget(currentPage: number, turnsOnSwipe: false)
                    : BookPage(
                        pageNumber: number,
                        themeMode: theme,
                        child: MushafPageView(pageNumber: number, turnsOnSwipe: false),
                      ),
              ),
            ),
          ),
        ),
        Positioned(
          top: -7,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(child: _Ribbon(laid: ribbon == page || (twoPages && ribbon == page + 1))),
          ),
        ),
      ],
    );
  }

  Widget _topBar(int page, AppColors colors, Aura aura) {
    final surah = SURAH_NAMES[surahForPage(page)]!;
    final ribbon = ref.watch(ribbonProvider);
    final here = ribbon == page;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            container: true,
            button: true,
            hint: 'Find a surah or page',
            child: GlassPanel(
              colors: colors,
              padding: EdgeInsets.zero,
              child: InkWell(
                onTap: _openPicker,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 16, 0),
                  // The bar keeps its height, however large the text.
                  child: MediaQuery.withNoTextScaling(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                surah.englishName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.title(colors.foreground, size: 16.5),
                              ),
                              Text(
                                'Juz ${juzForPage(page)}  ·  Page $page',
                                maxLines: 1,
                                style: TextStyle(fontSize: 12.5, color: colors.foreground.withValues(alpha: 0.75)),
                              ),
                            ],
                          ),
                        ),
                        Icon(Qalam.chevronDown, size: 20, color: colors.foreground),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        GlassPanel(
          colors: colors,
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: SizedBox(
            height: _topHeight,
            child: Row(
              children: [
                IconButton(
                  tooltip: here ? 'Take the ribbon out' : 'Lay the ribbon here',
                  onPressed: () => _toggleRibbon(page),
                  icon: QalamIcon(
                    Qalam.bookmark,
                    size: 22,
                    color: here ? ribbonColour : colors.foreground,
                    nuqta: here ? aura.glow : null,
                  ),
                ),
                IconButton(
                  tooltip: 'Reading options',
                  onPressed: _openSettings,
                  icon: QalamIcon(Qalam.tune, size: 22, color: colors.foreground, nuqta: aura.mid),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// One bar, for turning to a page, for the player, or for reciting.
  Widget _dock(int page, AppColors colors, Aura aura, bool listening, bool reciting) {
    return GlassPanel(
      colors: colors,
      radius: 34,
      padding: const EdgeInsets.all(8),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        alignment: Alignment.bottomCenter,
        child: listening
            ? Consumer(builder: (context, ref, _) {
                final key = ref.watch(audioPlayerProvider.select((s) => s.currentVerseKey));
                return PlayerControls(
                  colors: colors,
                  aura: aura,
                  title: key == null ? 'Listen' : 'Ayah ${key.split(':').last}',
                  whole: 'the page',
                  still: true,
                  onStop: _stopListening,
                );
              })
            : reciting
                ? RecitePanel(
                    colors: colors,
                    aura: aura,
                    onAgain: () => _startReciting(page),
                    onReview: () => _review(colors),
                  )
                : SizedBox(
                    height: _dockHeight - 16,
                    child: Row(
                      children: [
                        SizedBox.square(
                          dimension: 48,
                          child: IconButton(
                            tooltip: 'Listen',
                            onPressed: () => _listen(page),
                            icon: QalamIcon(Qalam.headphones, size: 24, color: colors.foreground, nuqta: aura.mid),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: PageDial(
                            colors: colors,
                            aura: aura,
                            page: page,
                            ribbon: ref.watch(ribbonProvider),
                            onPeek: (page) => _peek.value = page,
                            onPage: ref.read(quranPageProvider.notifier).goToPage,
                          ),
                        ),
                        const SizedBox(width: 8),
                        MediaQuery.withClampedTextScaling(
                          maxScaleFactor: 1.2,
                          child: AuraButton(
                            aura: aura,
                            label: 'Recite',
                            icon: Qalam.mic,
                            compact: true,
                            onPressed: () => _startReciting(page),
                          ),
                        ),
                      ],
                    ),
                  ),
      ),
    );
  }
}

/// Lifts the book into its place as the tab opens.
class _Arrive extends StatelessWidget {
  final Widget child;
  const _Arrive({required this.child});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: Ambient.moves(context) ? 0 : 1, end: 1),
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
        builder: (context, t, child) => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 26 * (1 - t)),
            child: Transform.scale(scale: 0.965 + 0.035 * t, child: child),
          ),
        ),
        child: child,
      );
}

/// The page the dial is running over, while it runs.
class _Peek extends StatelessWidget {
  final ValueNotifier<int?> page;
  final AppColors colors;
  const _Peek({required this.page, required this.colors});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: page,
        builder: (context, page, _) => AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          transitionBuilder: (child, t) => FadeTransition(
            opacity: t,
            child: ScaleTransition(scale: Tween(begin: 0.9, end: 1.0).animate(t), child: child),
          ),
          child: page == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: MediaQuery.withNoTextScaling(
                    child: SizedBox(
                      width: 214,
                      height: 128,
                      child: AuraCard(
                        aura: auraOfSurah(surahForPage(page)),
                        core: const AuraInset(18),
                        clear: false,
                        padding: const EdgeInsets.symmetric(horizontal: 26),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('$page', style: AppText.display(Colors.white, size: 40)),
                            const SizedBox(height: 2),
                            Text(
                              '${SURAH_NAMES[surahForPage(page)]!.englishName}  ·  Juz ${juzForPage(page)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      );
}

/// The silk ribbon that marks a page. It drops in from the head of the book.
class _Ribbon extends StatelessWidget {
  final bool laid;
  const _Ribbon({required this.laid});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: laid ? 1 : 0),
        duration: Duration(milliseconds: Ambient.moves(context) ? (laid ? 620 : 240) : 0),
        curve: laid ? Curves.easeOutBack : Curves.easeIn,
        builder: (context, t, _) => CustomPaint(size: Size(17, 37 * math.max(0, t)), painter: const _RibbonPainter()),
      );
}

class _RibbonPainter extends CustomPainter {
  const _RibbonPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.height < 8) return;
    final area = Offset.zero & size;
    final silk = Path()
      ..moveTo(0, 2)
      ..quadraticBezierTo(0, 0, 2, 0)
      ..lineTo(size.width - 2, 0)
      ..quadraticBezierTo(size.width, 0, size.width, 2)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width / 2, size.height - 6)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      silk.shift(const Offset(0, 2)),
      Paint()
        ..color = const Color(0x55000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawPath(
      silk,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF8E0F33), Color(0xFFE0436B), Color(0xFFC21D4B), Color(0xFF8E0F33)],
          stops: [0, 0.35, 0.62, 1],
        ).createShader(area),
    );
    // Where it bends over the head of the page.
    canvas.drawPath(
      silk,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x66000000), Color(0x33FFFFFF), Color(0x00FFFFFF)],
          stops: [0.02, 0.24, 0.5],
        ).createShader(area),
    );
  }

  @override
  bool shouldRepaint(_RibbonPainter old) => false;
}

/// The way back to the ribbon, over the list of surahs.
class _RibbonRow extends ConsumerWidget {
  final int page;
  final VoidCallback onTap;
  const _RibbonRow({required this.page, required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
    return AppCard(
      colors: colors,
      padding: EdgeInsets.zero,
      child: AppRow(
        colors: colors,
        icon: Qalam.bookmark,
        tint: ribbonColour,
        title: 'Go to the ribbon',
        subtitle: 'Page $page, ${SURAH_NAMES[surahForPage(page)]!.englishName}',
        onTap: onTap,
      ),
    );
  }
}

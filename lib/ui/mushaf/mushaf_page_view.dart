import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/quran_types.dart';
import '../../core/models/recitation.dart';
import '../../core/models/qvp_models.dart';
import '../../core/models/quran_dressing_catalog.dart';
import '../../core/models/qvp_dress.dart';
import '../../core/models/qcf4_models.dart';
import '../../core/utils/wbw_bundle_helper.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/audio_player_provider.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/recite_provider.dart';
import '../../providers/settings_provider.dart';
import 'madani_frame_widget.dart';
import 'page_fit.dart';
import 'page_light.dart';
import '../common/aura.dart';
import '../common/light.dart';
import '../explore/ayah_card.dart';

class MushafPageView extends ConsumerStatefulWidget {
  final int pageNumber;
  final bool isSinglePage;

  /// False when a [PageTurner] around the page handles swipes.
  final bool turnsOnSwipe;

  /// Draws the mushaf page itself whatever the reading options say, for previews.
  final bool pageOnly;

  const MushafPageView({
    super.key,
    required this.pageNumber,
    this.isSinglePage = true,
    this.turnsOnSwipe = true,
    this.pageOnly = false,
  });

  @override
  ConsumerState<MushafPageView> createState() => _MushafPageViewState();
}

/// The top of a page, drawn without any gestures, for the Practice card.
class MushafPagePreview extends ConsumerWidget {
  final int pageNumber;

  const MushafPagePreview({super.key, required this.pageNumber});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(qvpPageProvider(pageNumber)).value;
    if (data == null || data.width <= 0) return const SizedBox.shrink();
    final settings = ref.watch(settingsProvider);

    return IgnorePointer(
      child: ClipRect(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth - 32;
            return OverflowBox(
              alignment: Alignment.topCenter,
              maxHeight: double.infinity,
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: CustomPaint(
                  size: Size(width, width * (data.height + 1.6) / (data.width + 1.0)),
                  painter: _QvpPagePainter(
                    page: data,
                    dress: ref.watch(ayahDressProvider).value,
                    surahHeaderDress: ref.watch(surahHeaderDressProvider).value,
                    pageState: QuranPageState(
                      currentPage: pageNumber,
                      showWordByWord: false,
                      showTranslation: false,
                      twoPageMode: false,
                      simpleMode: false,
                    ),
                    settings: settings,
                    colors: AppColors.fromMode(settings.theme),
                    wbwMap: const {},
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FloatingMeaningData {
  /// The word on the screen.
  final Rect word;
  final Aura aura;
  final String meaning;
  final int hoverFontSize;

  const _FloatingMeaningData({
    required this.word,
    required this.aura,
    required this.meaning,
    required this.hoverFontSize,
  });
}

class _FloatingMeaningOverlay extends StatelessWidget {
  final ValueNotifier<_FloatingMeaningData?> dataNotifier;
  final VoidCallback onDismiss;

  const _FloatingMeaningOverlay({
    required this.dataNotifier,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<_FloatingMeaningData?>(
      valueListenable: dataNotifier,
      builder: (context, data, _) {
        if (data == null || data.meaning.trim().isEmpty) {
          return const SizedBox.shrink();
        }

        return LayoutBuilder(
          builder: (context, box) => CustomSingleChildLayout(
            delegate: _BesideWord(data.word, MediaQuery.paddingOf(context).top + 10),
            child: Semantics(
              liveRegion: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onDismiss,
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(data.word),
                  tween: Tween(begin: 0, end: 1),
                  duration: Duration(milliseconds: Ambient.moves(context) ? 260 : 0),
                  curve: Curves.easeOutBack,
                  builder: (context, t, child) => Opacity(
                    opacity: t.clamp(0, 1),
                    child: Transform.scale(scale: 0.86 + 0.14 * t, child: child),
                  ),
                  child: CustomPaint(
                    painter: _BubblePainter(data.word, data.aura, MediaQuery.paddingOf(context).top + 10, box.maxWidth),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 9, 18, 10),
                      child: Text(
                        data.meaning,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          inherit: false,
                          fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
                          color: Aura.ink,
                          fontSize: data.hoverFontSize.toDouble(),
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Sets the bubble over its word, or under it near the top of the screen.
class _BesideWord extends SingleChildLayoutDelegate {
  final Rect word;
  final double top;
  const _BesideWord(this.word, this.top);

  static const _off = 13.0;
  static const _edge = 14.0;

  static double leftOf(Rect word, double width, double screen) =>
      (word.center.dx - width / 2).clamp(_edge, math.max(_edge, screen - width - _edge)).toDouble();

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(maxWidth: math.min(480, constraints.maxWidth - _edge * 2), minWidth: 56);

  @override
  Offset getPositionForChild(Size size, Size child) => Offset(
        leftOf(word, child.width, size.width),
        word.top - _off - child.height < top ? word.bottom + _off : word.top - _off - child.height,
      );

  @override
  bool shouldRelayout(_BesideWord old) => old.word != word || old.top != top;
}

/// A drop of coloured glass with a nuqta that points at the word.
class _BubblePainter extends CustomPainter {
  final Rect word;
  final Aura aura;
  final double top;
  final double screen;
  const _BubblePainter(this.word, this.aura, this.top, this.screen);

  @override
  void paint(Canvas canvas, Size size) {
    final over = word.top - _BesideWord._off - size.height >= top;
    final area = Offset.zero & size;
    final pane = RSuperellipse.fromRectAndRadius(area, Radius.circular(math.min(20, size.height / 2)));
    castAround(canvas, pane, aura.mid.withValues(alpha: 0.5), drop: 5);
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [aura.shift, aura.edge],
      ).createShader(area);
    // The bubble may have been held back by the edge of the screen.
    final left = _BesideWord.leftOf(word, size.width, screen);
    final x = (word.center.dx - left)
        .clamp(math.min(18.0, size.width / 2), math.max(size.width / 2, size.width - 18))
        .toDouble();
    final y = over ? size.height : 0.0;
    canvas.drawPath(
      Path()
        ..moveTo(x, y - 7)
        ..lineTo(x + 7, y)
        ..lineTo(x, y + 7)
        ..lineTo(x - 7, y)
        ..close(),
      Paint()..color = over ? aura.edge : aura.shift,
    );
    canvas.drawRSuperellipse(pane, fill);
    GlassRim(radius: math.min(20, size.height / 2)).paint(canvas, size);
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.word != word || old.aura != aura || old.top != top;
}

class _MushafPageViewState extends ConsumerState<MushafPageView> {
  OverlayEntry? _tooltipOverlay;
  final ValueNotifier<_FloatingMeaningData?> _tooltipNotifier = ValueNotifier<_FloatingMeaningData?>(null);
  final ValueNotifier<HighlightWord?> _selectedWordNotifier = ValueNotifier<HighlightWord?>(null);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _ensureOverlayMounted();
    });
  }

  void _ensureOverlayMounted() {
    if (_tooltipOverlay == null && mounted) {
      final overlay = Overlay.of(context);
      _tooltipOverlay = OverlayEntry(
        builder: (context) => _FloatingMeaningOverlay(
          dataNotifier: _tooltipNotifier,
          onDismiss: () => _dismissTooltip(clearSelection: true),
        ),
      );
      overlay.insert(_tooltipOverlay!);
    }
  }

  void _dismissTooltip({bool clearSelection = true}) {
    // Keep OverlayEntry permanently mounted for 0ms synchronous latency on subsequent taps.
    // Simply set notifier to null so it renders SizedBox.shrink().
    _tooltipNotifier.value = null;
    if (clearSelection) {
      _selectedWordNotifier.value = null;
      ref.read(quranPageProvider.notifier).setSelectedWord(null);
    }
  }

  /// A tap that is not on a word closes the meaning popup, or else shows and
  /// hides the bars around the page.
  void _tapAway() {
    if (_selectedWordNotifier.value != null || _tooltipNotifier.value != null) {
      _dismissTooltip(clearSelection: true);
    } else {
      ref.read(quranPageProvider.notifier).toggleFullScreen();
    }
  }

  void _onWordSelected(
    HighlightWord? highlightWord,
    Rect onScreen,
    String meaning,
    int hoverFontSize,
  ) {
    _selectedWordNotifier.value = highlightWord;
    ref.read(quranPageProvider.notifier).setSelectedWord(highlightWord);
    _showMeaning(highlightWord, onScreen, meaning, hoverFontSize);
  }

  void _showMeaning(
    HighlightWord? word,
    Rect onScreen,
    String meaning,
    int hoverFontSize,
  ) {
    if (!mounted) return;
    // The finger lifting after a long press must not cover the ayah sheet.
    if (meaning.trim().isEmpty || ref.read(quranPageProvider).activeAyahSheetKey != null) {
      _tooltipNotifier.value = null;
      return;
    }

    final data = _FloatingMeaningData(
      word: onScreen,
      aura: auraOfSurah(int.parse(word?.verseKey.split(':').first ?? '1')),
      meaning: meaning,
      hoverFontSize: hoverFontSize,
    );

    _ensureOverlayMounted();
    _tooltipNotifier.value = data;
  }

  @override
  void didUpdateWidget(covariant MushafPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNumber != widget.pageNumber) {
      _tooltipNotifier.value = null;
      _selectedWordNotifier.value = null;
      Future.microtask(() {
        if (mounted) {
          ref.read(quranPageProvider.notifier).setSelectedWord(null);
        }
      });
    }
  }

  @override
  void dispose() {
    _tooltipNotifier.value = null;
    _tooltipOverlay?.remove();
    _tooltipOverlay = null;
    _tooltipNotifier.dispose();
    _selectedWordNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(quranPageProvider.select((s) => s.activeAyahSheetKey), (_, key) {
      if (key != null) _tooltipNotifier.value = null;
    });
    // Cleared from outside, e.g. before the reader opens a sheet over the page.
    ref.listen(quranPageProvider.select((s) => s.selectedWord), (_, word) {
      if (word != null) return;
      _tooltipNotifier.value = null;
      _selectedWordNotifier.value = null;
    });
    final showWordByWord = ref.watch(quranPageProvider.select((s) => s.showWordByWord)) && !widget.pageOnly;
    final twoPageMode = ref.watch(quranPageProvider.select((s) => s.twoPageMode));
    final simpleMode = ref.watch(quranPageProvider.select((s) => s.simpleMode));
    final highlightVerseKey = ref.watch(quranPageProvider.select((s) => s.highlightVerseKey));
    final highlightWord = ref.watch(quranPageProvider.select((s) => s.highlightWord));
    final settings = ref.watch(settingsProvider);
    final colors = AppColors.fromMode(settings.theme);
    final recitation = ref.watch(readerRecitationProvider);

    final pageState = QuranPageState(
      currentPage: widget.pageNumber,
      showTranslation: false,
      showWordByWord: showWordByWord,
      twoPageMode: twoPageMode,
      simpleMode: simpleMode,
      highlightVerseKey: highlightVerseKey,
      highlightWord: highlightWord,
      selectedWord: _selectedWordNotifier.value,
    );

    final qvpAsync = ref.watch(qvpPageProvider(widget.pageNumber));
    final ayahDressAsync = ref.watch(ayahDressProvider);
    final dress = ayahDressAsync.value;
    final surahHeaderDressAsync = ref.watch(surahHeaderDressProvider);
    final surahHeaderDress = surahHeaderDressAsync.value;
    final frameDressAsync = ref.watch(frameDressProvider);
    final frameDressData = frameDressAsync.value;
    final wbwAsync = ref.watch(wbwDataProvider(widget.pageNumber));

    return qvpAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: Color(0xFFC59B27), strokeWidth: 2),
      ),
      error: (err, stack) {
        debugPrint('QVP MushafPageView error for page ${widget.pageNumber}: $err\n$stack');
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              'Failed to load Quran page ${widget.pageNumber}: $err',
              style: TextStyle(color: colors.muted),
              textAlign: TextAlign.center,
            ),
          ),
        );
      },
      data: (pageData) {
        final int surahNum = pageData.words.isNotEmpty
            ? pageData.words.first.surah
            : (pageData.decorations.isNotEmpty ? pageData.decorations.first.surah : 1);
        final surahTitle = getVocalizedSurahTitle(surahNum);

        final juzObj = JUZ_DATA.reversed.firstWhere(
          (j) => widget.pageNumber >= j.startPage,
          orElse: () => JUZ_DATA.first,
        );
        final juzTitle = juzObj.name;

        final wbwMap = wbwAsync.value ?? {};

        return MadaniFrameWidget(
          pageNumber: widget.pageNumber,
          surahTitle: surahTitle,
          juzTitle: juzTitle,
          isSinglePage: widget.isSinglePage,
          themeMode: settings.theme,
          frameDress: settings.frameDress,
          frameDressData: frameDressData,
          onBackgroundTap: _tapAway,
          builder: (context, frameWidth, frameHeight) {
            final frameMeta = QuranDressingCatalog.getFrameMeta(settings.frameDress);
            final double slotWidth = frameWidth * (1.0 - frameMeta.slotInsetLeftRatio - frameMeta.slotInsetRightRatio);
            final double slotHeight =
                frameHeight * (1.0 - frameMeta.slotInsetTopRatio - frameMeta.slotInsetBottomRatio);

            return SizedBox(
              width: slotWidth,
              height: slotHeight,
              child: _QvpMushafCanvas(
                page: pageData,
                dress: dress,
                surahHeaderDress: surahHeaderDress,
                pageState: pageState,
                selectedWordNotifier: _selectedWordNotifier,
                settings: settings,
                colors: colors,
                wbwMap: wbwMap,
                recitation: recitation.marking ? recitation : null,
                isPlaying: ref.watch(audioPlayerProvider.select((s) => s.isPlaying)),
                activePlayingVerseKey:
                    ref.watch(audioPlayerProvider.select((s) => s.currentVerseKey)) ?? pageState.highlightVerseKey,
                onWordSelect: (highlightWord, onScreen, meaning) {
                  _onWordSelected(
                    highlightWord,
                    onScreen,
                    meaning,
                    settings.hoverFontSize,
                  );
                },
                onPageSwipe: !widget.turnsOnSwipe
                    ? null
                    : (isNext) {
                        _dismissTooltip(clearSelection: true);
                        if (isNext) {
                          ref.read(quranPageProvider.notifier).nextPage();
                        } else {
                          ref.read(quranPageProvider.notifier).prevPage();
                        }
                      },
                onWordDoubleTap: (verseKey, wordIndex) {
                  _dismissTooltip(clearSelection: true);
                  ref.read(audioPlayerProvider.notifier).seekToWord(verseKey, wordIndex);
                },
                onWordSeek: (verseKey, wordIndex) {
                  ref.read(audioPlayerProvider.notifier).seekToWord(verseKey, wordIndex);
                },
                onAyahMarkerDoubleTap: (verseKey) {
                  _dismissTooltip(clearSelection: true);
                  ref.read(audioPlayerProvider.notifier).seekToWord(verseKey, 0);
                },
                onFullScreenToggle: () {
                  _dismissTooltip(clearSelection: true);
                  ref.read(quranPageProvider.notifier).toggleFullScreen();
                },
                onEmptyTap: _tapAway,
                onScrubbing: (scrubbing) => ref.read(pageTurnLockProvider.notifier).state = scrubbing,
                onWordLongPress: (word) {
                  ref.read(quranPageProvider.notifier).openAyahSheet(word.verseKey);
                },
                onAyahMarkerTap: (verseKey) {
                  _dismissTooltip(clearSelection: true);
                  final isPlaying = ref.read(audioPlayerProvider).isPlaying;
                  final currentPlaying = ref.read(audioPlayerProvider).currentVerseKey;
                  final highlightedKey = ref.read(quranPageProvider).highlightVerseKey;
                  if (isPlaying && (currentPlaying == verseKey || highlightedKey == verseKey)) {
                    ref.read(audioPlayerProvider.notifier).pause();
                    ref.read(quranPageProvider.notifier).setHighlightVerseKey(null);
                  } else {
                    ref.read(quranPageProvider.notifier).setHighlightVerseKey(verseKey);
                    ref.read(audioPlayerProvider.notifier).playAyah(verseKey);
                  }
                },
              ),
            );
          },
        );
      },
    );
  }
}

class _QvpMushafCanvas extends StatefulWidget {
  final QvpDecodedPage page;
  final QvpAyahDress? dress;
  final QvpSurahHeaderDress? surahHeaderDress;
  final QuranPageState pageState;
  final ValueNotifier<HighlightWord?> selectedWordNotifier;
  final SettingsState settings;
  final AppColors colors;
  final Map<String, List<String>> wbwMap;
  final bool isPlaying;
  final RecitationState? recitation;
  final String? activePlayingVerseKey;
  final void Function(HighlightWord highlightWord, Rect onScreen, String meaning) onWordSelect;
  final void Function(String verseKey, int wordIndex)? onWordDoubleTap;
  final void Function(String verseKey, int wordIndex)? onWordSeek;
  final void Function(String verseKey)? onAyahMarkerDoubleTap;
  final VoidCallback? onFullScreenToggle;
  final void Function(QvpWordData word) onWordLongPress;
  final void Function(String verseKey) onAyahMarkerTap;
  final VoidCallback? onEmptyTap;
  final void Function(bool isNext)? onPageSwipe;

  /// Told while a finger drags the highlighted word, so the page stays put.
  final void Function(bool scrubbing)? onScrubbing;

  const _QvpMushafCanvas({
    required this.page,
    this.dress,
    this.surahHeaderDress,
    required this.pageState,
    required this.selectedWordNotifier,
    required this.settings,
    required this.colors,
    required this.wbwMap,
    this.isPlaying = false,
    this.recitation,
    this.activePlayingVerseKey,
    required this.onWordSelect,
    this.onWordDoubleTap,
    this.onWordSeek,
    this.onAyahMarkerDoubleTap,
    this.onFullScreenToggle,
    required this.onWordLongPress,
    required this.onAyahMarkerTap,
    this.onEmptyTap,
    this.onPageSwipe,
    this.onScrubbing,
  });

  @override
  State<_QvpMushafCanvas> createState() => _QvpMushafCanvasState();
}

class _QvpMushafCanvasState extends State<_QvpMushafCanvas> {
  Rect? _activeHighlightRect;
  bool _isDraggingHighlight = false;
  bool _wasAlreadySelectedOnDown = false;
  String? _tappedAyahMarkerKey;
  QvpWordData? _pendingTappedWord;
  WbwBundle? _pendingBundle;
  QvpWordData? _lastSelectedWord;
  Offset? _downPos;
  Offset? _lastTapPos;
  DateTime? _lastTapTime;
  Timer? _longPressTimer;

  @override
  void didUpdateWidget(covariant _QvpMushafCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page) {
      _activeHighlightRect = null;
      _lastSelectedWord = null;
      _isDraggingHighlight = false;
      _longPressTimer?.cancel();
      _longPressTimer = null;
    }
  }

  @override
  void dispose() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
    super.dispose();
  }

  Rect? _calculateHighlightRect(
    HighlightWord hlWord,
    double offsetX,
    double offsetY,
    double scale,
    double shiftX,
  ) {
    final indices = hlWord.wordIndices ?? [hlWord.wordIndex];
    double minX = double.infinity;
    double maxX = -double.infinity;
    double minY = double.infinity;
    double maxY = -double.infinity;

    bool found = false;
    for (final w in widget.page.words) {
      if (w.verseKey == hlWord.verseKey && indices.contains(w.word - 1)) {
        found = true;
        if (w.x0 < minX) minX = w.x0;
        if (w.x1 > maxX) maxX = w.x1;
        if (w.y0 < minY) minY = w.y0;
        if (w.y1 > maxY) maxY = w.y1;
      }
    }

    if (!found) return null;

    final left = (minX - 1.8 + shiftX) * scale + offsetX;
    final right = (maxX + 1.8 + shiftX) * scale + offsetX;
    final top = (minY - 1.5) * scale + offsetY;
    final bottom = (maxY + 1.5) * scale + offsetY;

    return Rect.fromLTRB(left, top, right, bottom);
  }

  bool _isInsideHighlight(Offset local, Rect? highlightRect) {
    if (highlightRect == null) return false;
    return highlightRect.inflate(18.0).contains(local);
  }

  void _selectWordAt(
    QvpWordData word,
    WbwBundle bundle,
    RenderBox box,
    double offsetX,
    double offsetY,
    double scale,
    double shiftX,
  ) {
    _lastSelectedWord = word;

    // Find all words in this bundle present on the current page
    final bundleWords =
        widget.page.words.where((w) => w.verseKey == word.verseKey && bundle.wordIndices.contains(w.word - 1)).toList();

    // Group by the word's lineIndex for accurate horizontal centering
    final sameLineWords = bundleWords.where((w) => w.lineIndex == word.lineIndex).toList();
    final wordsToCenter = sameLineWords.isNotEmpty ? sameLineWords : (bundleWords.isNotEmpty ? bundleWords : [word]);

    var minX = wordsToCenter.first.x0, maxX = wordsToCenter.first.x1;
    for (final bw in wordsToCenter) {
      minX = math.min(minX, bw.x0);
      maxX = math.max(maxX, bw.x1);
    }
    var minY = word.y0, maxY = word.y1;
    for (final w in widget.page.words) {
      if (w.lineIndex != word.lineIndex) continue;
      minY = math.min(minY, w.y0);
      maxY = math.max(maxY, w.y1);
    }
    // Through the box, wherever the page lies on the screen.
    Offset at(double x, double y) => box.localToGlobal(Offset(offsetX + (x + shiftX) * scale, offsetY + y * scale));
    final onScreen = Rect.fromPoints(at(minX, minY), at(maxX, maxY));

    final hl = HighlightWord(
      verseKey: word.verseKey,
      wordIndex: bundle.headIndex,
      wordIndices: bundle.wordIndices,
      bundle: bundle.isBundle,
    );

    _activeHighlightRect = _calculateHighlightRect(hl, offsetX, offsetY, scale, shiftX);

    widget.onWordSelect(
      hl,
      onScreen,
      bundle.meaning,
    );
  }

  void _onPointerDown(
    PointerDownEvent event,
    RenderBox box,
    double offsetX,
    double offsetY,
    double scale,
    double shiftX,
  ) {
    _longPressTimer?.cancel();
    _longPressTimer = null;
    _pendingTappedWord = null;
    _pendingBundle = null;

    final local = event.localPosition;
    _downPos = local;

    final px = (local.dx - (offsetX + shiftX * scale)) / scale;
    final py = (local.dy - offsetY) / scale;

    // 1. Check if touching the active highlighted box
    final isTouchOnHighlight = _isInsideHighlight(local, _activeHighlightRect);

    // 2. Check ayah marker
    final dec = widget.page.hitTestDecoration(px, py);
    if (dec != null && dec.ayah > 0) {
      _tappedAyahMarkerKey = '${dec.surah}:${dec.ayah}';
      _isDraggingHighlight = false;
      return;
    }
    _tappedAyahMarkerKey = null;

    if (isTouchOnHighlight) {
      // User touched the highlighted box directly -> allow dragging that box!
      _isDraggingHighlight = true;
      _wasAlreadySelectedOnDown = true;
      widget.onScrubbing?.call(true);
      return;
    }

    _isDraggingHighlight = false;

    // 3. Check word hit test
    final word = widget.page.hitTestWord(px, py);
    if (word != null) {
      final wbwList = widget.wbwMap[word.verseKey];
      final tappedIndex = word.word - 1;
      final bundle = WbwBundleHelper.resolveBundle(wbwList, tappedIndex);

      final current = widget.selectedWordNotifier.value;
      final isSame = current != null &&
          current.verseKey == word.verseKey &&
          (current.wordIndex == bundle.headIndex ||
              (current.wordIndices != null && current.wordIndices!.contains(word.word - 1)));

      _wasAlreadySelectedOnDown = isSame;
      _pendingTappedWord = word;
      _pendingBundle = bundle;

      _longPressTimer = Timer(const Duration(milliseconds: 550), () {
        if (mounted && _downPos != null) {
          widget.onWordLongPress(word);
        }
      });
    } else {
      // Empty space touched
      _wasAlreadySelectedOnDown = false;
    }
  }

  void _onPointerMove(
    PointerMoveEvent event,
    RenderBox box,
    double offsetX,
    double offsetY,
    double scale,
    double shiftX,
  ) {
    final local = event.localPosition;
    if (_downPos != null && (local - _downPos!).distance > 8.0) {
      _longPressTimer?.cancel();
      _longPressTimer = null;
    }

    if (!_isDraggingHighlight) {
      // User is not dragging an active highlighted box.
      // Swipe/drag across screen will be treated as page turn in pointer up.
      // Do NOT scrub words.
      return;
    }

    final px = (local.dx - (offsetX + shiftX * scale)) / scale;
    final py = (local.dy - offsetY) / scale;

    final word = widget.page.hitTestWordForDrag(px, py);
    if (word != null) {
      final wbwList = widget.wbwMap[word.verseKey];
      final tappedIndex = word.word - 1;
      final bundle = WbwBundleHelper.resolveBundle(wbwList, tappedIndex);

      final current = widget.selectedWordNotifier.value;
      final isSame = current != null &&
          current.verseKey == word.verseKey &&
          (current.wordIndex == bundle.headIndex ||
              (current.wordIndices != null && current.wordIndices!.contains(word.word - 1)));

      if (!isSame) {
        _selectWordAt(word, bundle, box, offsetX, offsetY, scale, shiftX);
      }
    }
  }

  void _onPointerUp(
    PointerUpEvent event,
    RenderBox box,
    double offsetX,
    double offsetY,
    double scale,
    double shiftX,
  ) {
    _longPressTimer?.cancel();
    _longPressTimer = null;

    final local = event.localPosition;
    final downPos = _downPos ?? local;
    final delta = local - downPos;
    final isDrag = delta.distance >= 12.0;

    if (_isDraggingHighlight) {
      _isDraggingHighlight = false;
      widget.onScrubbing?.call(false);
      if (!isDrag) {
        _handleTapRelease(box, offsetX, offsetY, scale, shiftX, local, isTappedWord: true);
      }
      return;
    }

    // Gesture did NOT start on highlighted box
    if (isDrag) {
      final dx = delta.dx;
      if (dx.abs() >= 40.0) {
        // The mushaf reads right to left: dragging to the right goes forward.
        widget.onPageSwipe?.call(dx > 0);
      }
      _pendingTappedWord = null;
      _pendingBundle = null;
    } else {
      _handleTapRelease(box, offsetX, offsetY, scale, shiftX, local, isTappedWord: _pendingTappedWord != null);
    }
  }

  void _handleTapRelease(
    RenderBox box,
    double offsetX,
    double offsetY,
    double scale,
    double shiftX,
    Offset local, {
    required bool isTappedWord,
  }) {
    final now = DateTime.now();
    final isDoubleTap = _lastTapTime != null &&
        now.difference(_lastTapTime!) < const Duration(milliseconds: 350) &&
        _lastTapPos != null &&
        (local - _lastTapPos!).distance < 36.0;

    if (isDoubleTap) {
      _lastTapTime = null;
      _lastTapPos = null;

      final isPlaying = widget.isPlaying;
      final activeVerse = widget.activePlayingVerseKey;

      if (_tappedAyahMarkerKey != null) {
        if (isPlaying && activeVerse != null && _tappedAyahMarkerKey == activeVerse) {
          widget.onAyahMarkerDoubleTap?.call(_tappedAyahMarkerKey!);
        } else {
          widget.onFullScreenToggle?.call();
        }
      } else if (_lastSelectedWord != null && isTappedWord) {
        if (isPlaying && activeVerse != null && _lastSelectedWord!.verseKey == activeVerse) {
          widget.onWordDoubleTap?.call(
            _lastSelectedWord!.verseKey,
            _lastSelectedWord!.word - 1,
          );
        } else {
          widget.onFullScreenToggle?.call();
        }
      }
      _tappedAyahMarkerKey = null;
      _pendingTappedWord = null;
      _pendingBundle = null;
      return;
    }

    _lastTapTime = now;
    _lastTapPos = local;

    if (_tappedAyahMarkerKey != null) {
      widget.onAyahMarkerTap(_tappedAyahMarkerKey!);
      _tappedAyahMarkerKey = null;
      _pendingTappedWord = null;
      _pendingBundle = null;
      return;
    }

    if (isTappedWord && _pendingTappedWord != null && _pendingBundle != null) {
      final word = _pendingTappedWord!;
      final bundle = _pendingBundle!;

      if (_wasAlreadySelectedOnDown) {
        // Tapped already selected word without dragging -> toggle off
        _activeHighlightRect = null;
        widget.onEmptyTap?.call();
      } else {
        // Select word and show tooltip
        _selectWordAt(word, bundle, box, offsetX, offsetY, scale, shiftX);

        // If audio is currently playing -> seek audio immediately to this word!
        if (widget.isPlaying) {
          widget.onWordSeek?.call(word.verseKey, word.word - 1);
        }
      }
      _pendingTappedWord = null;
      _pendingBundle = null;
    } else {
      // Tapped empty space -> dismiss selection
      _activeHighlightRect = null;
      widget.onEmptyTap?.call();
      _pendingTappedWord = null;
      _pendingBundle = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fit = PageFit.of(widget.page, constraints.biggest);
        final scale = fit.scale, offsetX = fit.x, offsetY = fit.y;
        // Already part of the fit.
        const shiftX = 0.0;

        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) {
            final box = context.findRenderObject() as RenderBox?;
            if (box != null) {
              _onPointerDown(event, box, offsetX, offsetY, scale, shiftX);
            }
          },
          onPointerMove: (event) {
            final box = context.findRenderObject() as RenderBox?;
            if (box != null) {
              _onPointerMove(event, box, offsetX, offsetY, scale, shiftX);
            }
          },
          onPointerUp: (event) {
            final box = context.findRenderObject() as RenderBox?;
            if (box != null) {
              _onPointerUp(event, box, offsetX, offsetY, scale, shiftX);
            }
          },
          onPointerCancel: (event) {
            _longPressTimer?.cancel();
            _longPressTimer = null;
            if (_isDraggingHighlight) widget.onScrubbing?.call(false);
            _isDraggingHighlight = false;
          },
          child: CustomPaint(
            size: Size(constraints.maxWidth, constraints.maxHeight),
            painter: _QvpPagePainter(
              page: widget.page,
              dress: widget.dress,
              surahHeaderDress: widget.surahHeaderDress,
              pageState: widget.pageState,
              selectedWordListenable: widget.selectedWordNotifier,
              settings: widget.settings,
              colors: widget.colors,
              wbwMap: widget.wbwMap,
              isPlaying: widget.isPlaying,
              recitation: widget.recitation,
            ),
          ),
        );
      },
    );
  }
}

class _QvpPagePainter extends CustomPainter {
  final QvpDecodedPage page;
  final QvpAyahDress? dress;
  final QvpSurahHeaderDress? surahHeaderDress;
  final QuranPageState pageState;
  final ValueNotifier<HighlightWord?>? selectedWordListenable;
  final SettingsState settings;
  final AppColors colors;
  final Map<String, List<String>> wbwMap;

  /// While true the page follows the recitation: other ayahs fade back and the
  /// words already heard take the accent colour.
  final bool isPlaying;

  /// Marks from the recitation check: words heard, mistakes and hidden text.
  final RecitationState? recitation;

  _QvpPagePainter({
    required this.page,
    this.dress,
    this.surahHeaderDress,
    required this.pageState,
    this.selectedWordListenable,
    required this.settings,
    required this.colors,
    required this.wbwMap,
    this.isPlaying = false,
    this.recitation,
  }) : super(repaint: selectedWordListenable);

  @override
  void paint(Canvas canvas, Size size) {
    if (page.width <= 0 || page.height <= 0) return;

    final fit = PageFit.of(page, size);
    final scale = fit.scale;
    canvas.save();
    canvas.translate(fit.x, fit.y);
    canvas.scale(scale, scale);

    // The surah's band keeps its size on pages whose writing is brought closer.
    void onBand(VoidCallback draw) {
      if (!fit.closer) return draw();
      canvas.save();
      canvas.translate((fit.bandX - fit.x) / scale, (fit.bandY - fit.y) / scale);
      canvas.scale(fit.bandScale / scale);
      draw();
      canvas.restore();
    }

    // Build a map of line vertical bounds: lineIndex -> (minY, maxY)
    // Ensures all words on the same line have the exact same highlight height disregarding individual glyph shape
    final lineBounds = <int, ({double minY, double maxY})>{};
    for (final w in page.words) {
      final existing = lineBounds[w.lineIndex];
      if (existing == null) {
        lineBounds[w.lineIndex] = (minY: w.y0, maxY: w.y1);
      } else {
        lineBounds[w.lineIndex] = (
          minY: math.min(existing.minY, w.y0),
          maxY: math.max(existing.maxY, w.y1),
        );
      }
    }

    final light = PageLight.of(page.words.isEmpty ? 1 : page.words.first.surah, colors);

    // One even band behind a run of words: as tall as their line.
    RRect band(Iterable<QvpWordData> words, {double out = 1.8}) {
      final bounds = lineBounds[words.first.lineIndex]!;
      return RRect.fromRectAndRadius(
        Rect.fromLTRB(
          words.map((w) => w.x0).reduce(math.min) - out,
          bounds.minY - 1.5,
          words.map((w) => w.x1).reduce(math.max) + out,
          bounds.maxY + 1.5,
        ),
        const Radius.circular(7),
      );
    }

    /// The words of [of], line by line.
    Iterable<List<QvpWordData>> lines(bool Function(QvpWordData) of) {
      final found = <int, List<QvpWordData>>{};
      for (final w in page.words) {
        if (of(w)) (found[w.lineIndex] ??= []).add(w);
      }
      return found.values;
    }

    void glow(RRect at, {double strength = 1}) {
      canvas.drawRRect(
        at.inflate(1.5),
        Paint()
          ..color = light.halo.withValues(alpha: light.halo.a * strength)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawRRect(
        at,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: light.word,
          ).createShader(at.outerRect),
      );
      canvas.drawRRect(
        at,
        Paint()
          ..color = light.rim
          ..style = PaintingStyle.stroke
          ..strokeWidth = (1.1 / scale).clamp(0.5, 1.6),
      );
    }

    // Which ayah is being recited, when it is on this page.
    final recitingKey = isPlaying ? (pageState.highlightWord?.verseKey ?? pageState.highlightVerseKey) : null;
    final following = recitingKey != null && page.words.any((w) => w.verseKey == recitingKey);

    final take = recitation;
    bool wrong(WordRef at) => take?.mistakes.values.any((m) => m.includes(at)) ?? false;
    WordRef refOf(QvpWordData w) => WordRef(w.surah, w.ayah, w.word);

    // 1. Ayah Highlight Background
    final hlVerse = pageState.highlightVerseKey;
    if (hlVerse != null && !following && take == null) {
      for (final words in lines((w) => w.verseKey == hlVerse)) {
        canvas.drawRRect(band(words, out: 2.4), Paint()..color = light.ayah);
      }
    }

    // 2. Active Word Highlight Background (Recitation Audio Sync)
    final hlWord = take == null ? pageState.highlightWord : null;
    if (hlWord != null) {
      final indices = hlWord.wordIndices ?? [hlWord.wordIndex];
      for (final words in lines((w) => w.verseKey == hlWord.verseKey && indices.contains(w.word - 1))) {
        glow(band(words));
      }
    }

    // 2a. Recitation check: the word just heard and any mistakes.
    if (take != null) {
      for (final word in page.words) {
        final at = refOf(word);
        final isWrong = wrong(at);
        final isCurrent = take.active && at == take.current;
        if (!isWrong && !isCurrent) continue;
        const tint = Color(0xFFE5484D);
        final capsule = band([word]);
        if (!isWrong) {
          glow(capsule);
          continue;
        }
        canvas.drawRRect(capsule, Paint()..color = tint.withValues(alpha: 0.2));
        canvas.drawRRect(
          capsule,
          Paint()
            ..color = tint.withValues(alpha: 0.7)
            ..style = PaintingStyle.stroke
            ..strokeWidth = (1.2 / scale).clamp(0.6, 1.8),
        );
      }
    }

    // 2b. Selected Word Highlight Background (Manual Word-by-Word Selection)
    final selWord = selectedWordListenable?.value ?? pageState.selectedWord;
    if (selWord != null) {
      final indices = selWord.wordIndices ?? [selWord.wordIndex];
      for (final words in lines((w) => w.verseKey == selWord.verseKey && indices.contains(w.word - 1))) {
        glow(band(words));
      }
    }

    // Identify native ring paths to replace if custom dress is active
    final replacedRingPaths = <int>{};
    if (dress != null && dress!.picture != null) {
      for (final dec in page.decorations) {
        if (dec.decoration == 0 && dec.nPaths >= 2) {
          final p0 = page.paths[dec.firstPath];
          if (p0.kind == 3) {
            replacedRingPaths.add(dec.firstPath);
          }
        }
      }
    }

    // 3. Draw Custom Ayah Marker & Surah Header Dress Ornaments
    if (dress != null && dress!.picture != null) {
      for (final dec in page.decorations) {
        if (dec.decoration == 0 && dec.nPaths >= 2) {
          final ringPath = page.paths[dec.firstPath];
          final numeralPath = page.paths[dec.firstPath + 1];
          final cx = (numeralPath.box[0] + numeralPath.box[2]) / 2.0;
          final cy = (numeralPath.box[1] + numeralPath.box[3]) / 2.0;
          final ringH = ringPath.box[3] - ringPath.box[1];
          dress!.draw(
            canvas: canvas,
            cx: cx,
            cy: cy,
            ringHeight: ringH,
          );
        }
      }
    }

    if (surahHeaderDress != null) {
      for (final dec in page.decorations) {
        if (dec.decoration == 1) {
          // SURAH_NAME
          final box = dec.box;
          final titleCenterY = box != null
              ? (box[1] + box[3]) / 2.0
              : (page.paths[dec.firstPath].box[1] + page.paths[dec.firstPath].box[3]) / 2.0;
          onBand(() => surahHeaderDress!.draw(
                canvas: canvas,
                titleCenterY: titleCenterY,
                isDark: settings.theme == AppThemeMode.dark,
                pageWidth: page.width,
              ));
        }
      }
    }

    // 4. Draw Vector Paths (Ink and Ornaments)
    final inkPaint = Paint()
      ..color = colors.foreground
      ..isAntiAlias = true
      ..style = PaintingStyle.fill;

    final decPaint = Paint()
      ..color = colors.accent
      ..isAntiAlias = true
      ..style = PaintingStyle.fill;

    final decIndices = page.decorationPathIndices;
    final surahTitlePaths = <int>{};
    final basmalahPaths = <int>{};
    for (final dec in page.decorations) {
      if (dec.decoration == 1) {
        // SURAH_NAME
        for (var pi = dec.firstPath; pi < dec.firstPath + dec.nPaths; pi++) {
          surahTitlePaths.add(pi);
        }
      } else if (dec.decoration == 2) {
        // BASMALAH
        for (var pi = dec.firstPath; pi < dec.firstPath + dec.nPaths; pi++) {
          basmalahPaths.add(pi);
        }
      }
    }

    // Ink for words that are not being recited right now.
    final followPaints = <int, Paint>{};
    if (following) {
      final faded = Paint()
        ..color = colors.foreground.withValues(alpha: 0.38)
        ..isAntiAlias = true;
      final heard = Paint()
        ..color = light.heard
        ..isAntiAlias = true;
      final current = pageState.highlightWord;
      final currentFirst = current != null && current.verseKey == recitingKey
          ? (current.wordIndices ?? [current.wordIndex]).reduce(math.min)
          : 0;
      for (final word in page.words) {
        final paint = word.verseKey != recitingKey
            ? faded
            : word.word - 1 < currentFirst
                ? heard
                : null;
        if (paint == null) continue;
        for (var p = word.firstPath; p < word.firstPath + word.nPaths; p++) {
          followPaints[p] = paint;
        }
      }
    }

    if (take != null) {
      Paint ink(Color color) => Paint()
        ..color = color
        ..isAntiAlias = true;
      final heard = ink(light.heard);
      final mistaken = ink(const Color(0xFFE5484D));
      final waiting = ink(colors.foreground.withValues(alpha: take.hideText ? 0.0 : 0.38));
      for (final word in page.words) {
        final at = refOf(word);
        final paint = wrong(at)
            ? mistaken
            : take.recited(at)
                ? heard
                : waiting;
        for (var p = word.firstPath; p < word.firstPath + word.nPaths; p++) {
          followPaints[p] = paint;
        }
      }
    }

    final uiPaths = page.getUiPaths();
    for (var i = 0; i < uiPaths.length; i++) {
      if (replacedRingPaths.contains(i)) {
        // Skip native ring replaced by custom dress ornament
        continue;
      }
      if (decIndices.contains(i)) {
        if (page.paths[i].kind == 2 && dress != null) {
          // Ayah numeral inside the custom rosette slot:
          // Always use crisp foreground ink for optimal contrast on white slot
          canvas.drawPath(uiPaths[i], inkPaint);
        } else if (surahTitlePaths.contains(i)) {
          // Surah title calligraphy inside the illuminated header cartouche:
          // Always use crisp foreground ink for optimal contrast on cartouche slot
          onBand(() => canvas.drawPath(uiPaths[i], surahHeaderDress != null ? inkPaint : decPaint));
        } else if (basmalahPaths.contains(i)) {
          // Sacred Basmalah calligraphy: always draw with crisp foreground ink (black in light mode)!
          canvas.drawPath(uiPaths[i], inkPaint);
        } else {
          canvas.drawPath(uiPaths[i], decPaint);
        }
      } else {
        canvas.drawPath(uiPaths[i], followPaints[i] ?? inkPaint);
      }
    }

    // 5. Word-by-word meanings overlay if enabled
    if (pageState.showWordByWord) {
      final double fontSizeInPageUnits = (5.0 * (settings.mlFontSize / 100.0)).clamp(4.0, 7.5);
      final textStyle = TextStyle(
        color: colors.muted,
        fontSize: fontSizeInPageUnits,
        fontWeight: FontWeight.w500,
        height: 1.0,
      );
      final selectedTextStyle = TextStyle(
        color: light.heard,
        fontSize: fontSizeInPageUnits,
        fontWeight: FontWeight.bold,
        height: 1.0,
      );

      // A deep tail must not push its meaning into the next line.
      final lowest = <int, double>{
        for (final line in lines((_) => true))
          line.first.lineIndex: ([for (final w in line) w.y1]..sort())[(line.length - 1) * 3 ~/ 4] + 1,
      };

      for (final word in page.words) {
        final list = wbwMap[word.verseKey];
        if (list != null && word.word - 1 < list.length) {
          final meaning = list[word.word - 1];
          if (meaning.isNotEmpty) {
            final isSelected = selWord != null &&
                word.verseKey == selWord.verseKey &&
                (selWord.wordIndices?.contains(word.word - 1) ?? (word.word - 1) == selWord.wordIndex);

            final tp = TextPainter(
              text: TextSpan(text: meaning, style: isSelected ? selectedTextStyle : textStyle),
              textDirection: settings.language.wordLanguage.rightToLeft ? TextDirection.rtl : TextDirection.ltr,
              maxLines: 1,
            );
            tp.layout();
            // A gloss much wider than its word would run into the next one.
            final room = word.width * 1.15;
            if (tp.width > room) {
              tp.textScaler = TextScaler.linear((room / tp.width).clamp(0.5, 1.0));
              tp.layout();
            }
            final textX = word.centerX - tp.width / 2.0;
            final textY = math.min(word.y1, lowest[word.lineIndex]!) + 0.6;

            if (isSelected) {
              final pillRect = Rect.fromLTRB(
                textX - 1.5,
                textY - 0.5,
                textX + tp.width + 1.5,
                textY + tp.height + 0.5,
              );
              canvas.drawRRect(
                RRect.fromRectAndRadius(pillRect, const Radius.circular(2.0)),
                Paint()
                  ..color = light.ayah
                  ..style = PaintingStyle.fill,
              );
            }

            tp.paint(canvas, Offset(textX, textY));
          }
        }
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _QvpPagePainter oldDelegate) {
    return oldDelegate.page != page ||
        oldDelegate.isPlaying != isPlaying ||
        oldDelegate.recitation != recitation ||
        oldDelegate.dress != dress ||
        oldDelegate.surahHeaderDress != surahHeaderDress ||
        oldDelegate.pageState.highlightVerseKey != pageState.highlightVerseKey ||
        oldDelegate.pageState.highlightWord != pageState.highlightWord ||
        oldDelegate.pageState.selectedWord != pageState.selectedWord ||
        oldDelegate.pageState.showWordByWord != pageState.showWordByWord ||
        oldDelegate.settings.theme != settings.theme ||
        oldDelegate.settings.ayahDress != settings.ayahDress ||
        oldDelegate.settings.frameDress != settings.frameDress ||
        oldDelegate.settings.surahHeaderDress != settings.surahHeaderDress ||
        oldDelegate.settings.mlFontSize != settings.mlFontSize;
  }
}

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/ayah_ink.dart';
import '../../core/models/qcf4_models.dart';
import '../../core/models/quran_types.dart';
import '../../core/models/surah_pages.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_tab_provider.dart';
import '../../providers/audio_player_provider.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/reading_progress_provider.dart';
import '../../providers/service_providers.dart';
import '../../providers/settings_provider.dart';
import '../../providers/surah_provider.dart';
import '../audio/player_controls.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../common/light.dart';
import '../common/motion.dart';
import '../common/qalam.dart';
import 'ayah_card.dart';
import 'ayah_ink_view.dart';
import 'surah_sheets.dart';

/// A page is read once it has been in view this long, as in the mushaf.
const _readingTime = Duration(seconds: 8);

/// One surah, ayah by ayah, in the mushaf's own hand. The ayah being recited
/// lights up from behind.
class SurahScreen extends ConsumerStatefulWidget {
  final int surah;

  /// Opens at this ayah instead of the heading.
  final int? ayah;

  const SurahScreen({super.key, required this.surah, this.ayah});

  static Future<void> open(BuildContext context, int surah, {int? ayah}) =>
      Navigator.of(context).push(OpenRoute<void>(builder: (_) => SurahScreen(surah: surah, ayah: ayah)));

  @override
  ConsumerState<SurahScreen> createState() => _SurahScreenState();
}

class _SurahScreenState extends ConsumerState<SurahScreen> {
  static const _middle = ValueKey('middle');
  static const _barHeight = 52.0;

  late int _surah = widget.surah;

  /// The item the list is built out from: 0 is the heading, then the ayahs,
  /// then what comes after them. Both ways from it the list is lazy, so any
  /// ayah of the longest surah opens at once.
  late int _from = widget.ayah ?? 0;
  final _scroll = ScrollController(keepScrollOffset: false);
  final _cards = <int, BuildContext>{};
  final _heading = GlobalKey();

  /// The ayah at the top of what is being read, and whether the heading has
  /// gone by.
  late final _at = ValueNotifier(widget.ayah ?? 1);
  late final _past = ValueNotifier(widget.ayah != null);
  final _bars = ValueNotifier(true);

  /// Where this surah was left last time.
  int? _place;

  /// Whether the page keeps up with the reciter. A drag lets go.
  bool _follows = true;
  bool _started = false;
  bool _handedOver = false;
  DateTime _settles = DateTime(0);
  Timer? _readTimer;
  Timer? _placeTimer;
  int? _timedPage;

  late final AudioPlayerNotifier _player = ref.read(audioPlayerProvider.notifier);
  late final StateController<bool> _listening = ref.read(listeningProvider.notifier);
  late final SurahPlacesNotifier _places = ref.read(surahPlacesProvider.notifier);

  SurahText? get _text => ref.read(surahTextProvider(_surah)).valueOrNull;
  double get _inset => MediaQuery.paddingOf(context).top + _barHeight + 14;
  double get _foot => MediaQuery.paddingOf(context).bottom + 96;

  @override
  void initState() {
    super.initState();
    _player;
    _listening;
    _place = ref.read(surahPlacesProvider)[_surah];
    _places;
    _lookSoon();
    // A drill may have left one ayah repeating. Reading reads on.
    Future.microtask(() {
      if (!mounted) return;
      final audio = ref.read(audioPlayerProvider);
      if (!audio.isPlaying && audio.repeatMode == QuranRepeatMode.ayah) _player.setRepeatMode(QuranRepeatMode.none);
    });
  }

  @override
  void dispose() {
    _readTimer?.cancel();
    _placeTimer?.cancel();
    final player = _player, listening = _listening, places = _places;
    final surah = _surah, at = _at.value, length = _length, silent = _started && !_handedOver;
    // Providers can't change while the screen is being taken down.
    Future.microtask(() {
      if (!places.mounted) return;
      _remember(places, surah, at, length);
      if (silent) {
        player.stop();
        listening.state = false;
      }
      player.leaveSurah();
    });
    _scroll.dispose();
    _at.dispose();
    _past.dispose();
    _bars.dispose();
    super.dispose();
  }

  int _length = 0;

  /// Keeps the place reached in a surah. One only looked into keeps the place
  /// it had, and one read to its end starts over.
  static void _remember(SurahPlacesNotifier places, int surah, int at, int length) {
    if (at > 1 && places.mounted) places.keep(surah, at < length ? at : null);
  }

  // ── Moving ───────────────────────────────────────────────────────────────

  /// How far down this screen [y] in [box] is. The screen itself may still be on
  /// its way in, so its place on the display won't do.
  double _down(RenderBox box, [double y = 0]) =>
      box.localToGlobal(Offset(0, y), ancestor: context.findRenderObject()).dy;

  bool _looking = false;

  /// Looks once the list has been laid out where it was scrolled to.
  void _lookSoon() {
    if (_looking) return;
    _looking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _looking = false;
      _look();
    });
  }

  /// Sees which ayah is being read.
  void _look() {
    final text = mounted ? _text : null;
    if (text == null) return;
    final line = _inset + 36;
    int? found;
    var nearest = double.infinity;
    for (final MapEntry(key: ayah, value: card) in _cards.entries) {
      final box = card.mounted ? card.findRenderObject() : null;
      if (box is! RenderBox || !box.hasSize || !box.attached) continue;
      final top = _down(box);
      if (top + box.size.height > line && top < nearest) {
        nearest = top;
        found = ayah;
      }
    }
    final heading = _heading.currentContext?.findRenderObject();
    _past.value = heading is! RenderBox || !heading.attached || _down(heading, heading.size.height) < _inset + 30;
    if (found != null && found != _at.value) {
      _at.value = found;
      _placeTimer?.cancel();
      _placeTimer = Timer(const Duration(milliseconds: 600), () => _remember(_places, _surah, _at.value, _length));
    }
    final page = text.pageOf(_at.value.clamp(1, text.length));
    if (page == _timedPage) return;
    _timedPage = page;
    ref.read(qvpPageServiceProvider).preloadNeighborPages(page);
    _readTimer?.cancel();
    _readTimer = Timer(_readingTime, () {
      if (mounted) ref.read(readingProgressProvider.notifier).markRead(page);
    });
  }

  /// Goes to [ayah], or to the heading for 0.
  void _jump(int ayah) {
    setState(() => _from = ayah);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _lookSoon();
  }

  void _glideBy(double distance) {
    final at = _scroll.position;
    final to = (at.pixels + distance).clamp(at.minScrollExtent, at.maxScrollExtent);
    if ((to - at.pixels).abs() < 2) return;
    if (!Ambient.moves(context)) return at.jumpTo(to);
    _settles = DateTime.now().add(const Duration(milliseconds: 700));
    at.animateTo(to, duration: const Duration(milliseconds: 680), curve: Curves.easeInOutCubic);
  }

  /// Brings the ayah being recited under the title.
  void _bring(int ayah) {
    final card = _cards[ayah];
    final box = card != null && card.mounted ? card.findRenderObject() : null;
    if (box is! RenderBox || !box.hasSize) return _jump(ayah);
    final top = _down(box);
    final bottom = top + box.size.height;
    if (top >= _inset && bottom <= MediaQuery.sizeOf(context).height - _foot) return;
    _glideBy(top - _inset - 26);
  }

  /// Keeps the line being recited in sight, within an ayah taller than the
  /// screen.
  void _onLine(RenderBox box, Rect line) {
    if (!_follows || !_scroll.hasClients || DateTime.now().isBefore(_settles)) return;
    final top = _down(box, line.top);
    final bottom = top + line.height;
    if (top < _inset || bottom > MediaQuery.sizeOf(context).height - _foot) _glideBy(top - _inset - 60);
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification && n.dragDetails != null) _follows = false;
    if (n is UserScrollNotification && n.direction != ScrollDirection.idle) {
      _bars.value = n.direction == ScrollDirection.forward;
    }
    if (n is ScrollUpdateNotification) _lookSoon();
    return false;
  }

  /// Reads another surah in the same place.
  void _turnTo(int surah) {
    if (_started) {
      _player.stop();
      _listening.state = false;
      _player.leaveSurah();
      _started = false;
    }
    _placeTimer?.cancel();
    _remember(_places, _surah, _at.value, _length);
    setState(() {
      _surah = surah;
      _from = 0;
      _place = ref.read(surahPlacesProvider)[surah];
      _timedPage = null;
      _cards.clear();
    });
    _at.value = 1;
    _past.value = false;
    _bars.value = true;
    _lookSoon();
  }

  // ── Listening ────────────────────────────────────────────────────────────

  void _begin() {
    _started = true;
    _follows = true;
    _bars.value = true;
  }

  void _play(int ayah) {
    final text = _text;
    if (text == null) return;
    _begin();
    _player.playSurah(text.queue, text.pageOfKey, text.key(ayah));
  }

  /// Reads on from one word of an ayah.
  Future<void> _playWord(int ayah, int word) async {
    final text = _text;
    if (text == null) return;
    _begin();
    _player.useSurah(text.queue, text.pageOfKey);
    await _player.seekToWord(text.key(ayah), word);
  }

  void _stop() {
    _player.stop();
    _listening.state = false;
  }

  void _openMushaf(int ayah, {ReaderTask? task}) {
    final text = _text;
    if (text == null) return;
    _handedOver = task == null;
    if (task != null) {
      ref.read(readerIntentProvider.notifier).state = (task: task, verseKey: text.key(ayah));
    } else {
      final playing = ref.read(audioPlayerProvider).isPlaying;
      ref.read(quranPageProvider.notifier).goToPage(text.pageOf(ayah));
      ref.read(readingPlaceProvider.notifier).clear();
      if (!playing && ayah > 1) ref.read(quranPageProvider.notifier).setHighlightVerseKey(text.key(ayah));
      if (!playing) _handedOver = false;
    }
    ref.read(appTabProvider.notifier).state = AppTab.mushaf;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _more(int ayah) async {
    final text = _text;
    if (text == null) return;
    final chosen = await showAyahSheet(
      context,
      title: '${SURAH_NAMES[_surah]!.englishName}, ayah $ayah',
      page: text.pageOf(ayah),
    );
    if (!mounted || chosen == null) return;
    switch (chosen) {
      case AyahAction.play:
        _player.setRepeatMode(QuranRepeatMode.none);
        _play(ayah);
      case AyahAction.repeat:
        _player.setRepeatMode(QuranRepeatMode.ayah);
        _play(ayah);
      case AyahAction.recite:
        _openMushaf(ayah, task: ReaderTask.reciteHidden);
      case AyahAction.mushaf:
        _openMushaf(ayah);
      case AyahAction.copy:
        final meaning = ref.read(surahTranslationProvider(_surah)).valueOrNull?[text.key(ayah)];
        await Clipboard.setData(ClipboardData(
          text: [text.ayahs[ayah - 1], if (meaning != null) meaning, '(${text.key(ayah)})'].join('\n\n'),
        ));
        if (mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Ayah copied')));
    }
  }

  // ── Building ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
    final view = ref.watch(surahViewProvider);
    final text = ref.watch(surahTextProvider(_surah)).valueOrNull;
    final aura = auraOfSurah(_surah);
    _length = text?.length ?? 0;

    ref.listen(audioPlayerProvider.select((s) => s.currentVerseKey), (_, key) {
      if (key == null || !_follows || !key.startsWith('$_surah:')) return;
      final ayah = int.parse(key.split(':').last);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) _bring(ayah);
      });
    });
    ref.listen(surahTextProvider(_surah), (_, __) {
      _lookSoon();
    });

    final long = _length > 12;
    final side = EdgeInsets.only(left: AppSpace.gutter, right: AppSpace.gutter + (long ? 8 : 0));
    final count = text == null ? 1 : text.length + 2;
    final from = min(_from, count - 1);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayStyle(colors),
      child: PageWash(
        colors: colors,
        aura: aura,
        shade: true,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: LayoutBuilder(
            builder: (context, box) => Stack(
              children: [
                Positioned.fill(
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _onScroll,
                    child: CustomScrollView(
                      key: ValueKey(_surah),
                      controller: _scroll,
                      center: _middle,
                      // What the list opens at stands clear of the title.
                      anchor: (_inset / box.maxHeight).clamp(0, 1),
                      slivers: [
                        SliverPadding(
                          padding: side.copyWith(top: _inset),
                          sliver: SliverList.builder(
                            itemCount: from,
                            itemBuilder: (_, i) => _item(from - 1 - i, colors, aura, view, text),
                          ),
                        ),
                        SliverPadding(
                          key: _middle,
                          padding: side.copyWith(bottom: _foot + 12),
                          sliver: SliverList.builder(
                            itemCount: count - from,
                            itemBuilder: (_, i) => _item(from + i, colors, aura, view, text),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (long)
                  Positioned(
                    top: _inset + 24,
                    bottom: _foot + 24,
                    right: 0,
                    child: _Thread(
                        colors: colors,
                        aura: aura,
                        at: _at,
                        length: _length,
                        onAyah: (ayah) {
                          _follows = false;
                          _jump(ayah);
                        }),
                  ),
                Positioned(
                  top: MediaQuery.paddingOf(context).top + 4,
                  left: 12,
                  right: 12,
                  height: _barHeight,
                  child: _TopBar(
                    colors: colors,
                    surah: _surah,
                    text: text,
                    at: _at,
                    past: _past,
                    shown: _bars,
                    onTitle: () => _jump(0),
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: MediaQuery.paddingOf(context).bottom + 4,
                  child: _Dock(
                    colors: colors,
                    aura: aura,
                    surah: _surah,
                    at: _at,
                    shown: _bars,
                    onPlay: _play,
                    onStop: _stop,
                    onFind: (ayah) {
                      _follows = true;
                      _bring(ayah);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(int i, AppColors colors, Aura aura, SurahView view, SurahText? text) {
    if (i == 0) {
      return _Heading(
        key: _heading,
        colors: colors,
        aura: aura,
        surah: _surah,
        length: text?.length,
        view: view,
        place: _place,
        onPlay: () => _play(1),
        onMushaf: () => _openMushaf(1),
        onPlace: () => _jump(_place!),
      );
    }
    if (i > text!.length) return _After(colors: colors, surah: _surah, onSurah: _turnTo);
    final page = text.pageOf(i);
    return Column(
      key: ValueKey(i),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (i > 1 && page != text.pageOf(i - 1)) _PageLine(colors: colors, page: page),
        AyahCard(
          colors: colors,
          aura: aura,
          text: text,
          ayah: i,
          view: view,
          cards: _cards,
          onPlay: () => _play(i),
          onWord: (word) => _playWord(i, word),
          onMore: () => _more(i),
          onLine: _onLine,
        ),
        const SizedBox(height: AppSpace.gap),
      ],
    );
  }
}

/// The surah's name in the mushaf's hand, glowing in the dark of its card, and
/// how to read it.
class _Heading extends ConsumerWidget {
  final AppColors colors;
  final Aura aura;
  final int surah;
  final int? length;
  final SurahView view;
  final int? place;
  final VoidCallback onPlay;
  final VoidCallback onMushaf;
  final VoidCallback onPlace;

  const _Heading({
    super.key,
    required this.colors,
    required this.aura,
    required this.surah,
    required this.length,
    required this.view,
    required this.place,
    required this.onPlay,
    required this.onMushaf,
    required this.onPlace,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final first = SURAH_PAGE_MAP[surah]!;
    final page = ref.watch(qvpPageProvider(first)).valueOrNull;
    final name = page == null ? null : HeadingInk.name(page, surah);
    final basmala = page == null ? null : HeadingInk.basmala(page, surah);
    final meaning = page == null ? null : HeadingInk.meaning(page, surah);
    final language = ref.watch(settingsProvider.select((s) => s.language));
    final needed = switch (view) {
      SurahView.meaning => surahTranslationProvider(surah),
      SurahView.words => surahWordsProvider(surah),
      SurahView.arabic => null,
    };
    final got = needed == null ? null : ref.watch(needed);
    final missing = got is AsyncData<Map<String, Object>> && got.value.isEmpty;
    final facts = [
      if (length != null) '$length ayahs',
      MADINAN_SURAHS.contains(surah) ? 'Madinah' : 'Makkah',
      'Juz ${juzForPage(first)}',
    ].join('  ·  ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: Reveal.all([
        AuraCard(
          aura: aura,
          core: const AuraSpot(y: 88, size: Size(270, 104)),
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                label: 'Surah ${SURAH_NAMES[surah]!.name}',
                child: SizedBox(
                  height: 176,
                  child: Center(
                    child: AnimatedOpacity(
                      opacity: name == null ? 0 : 1,
                      duration: const Duration(milliseconds: 500),
                      child: SizedBox(
                        height: 62,
                        child: name == null ? null : HeadingInkView(ink: name, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 10, 6, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(SURAH_NAMES[surah]!.englishName, style: AppText.display(Aura.ink, size: 32)),
                    const SizedBox(height: 3),
                    Text(
                      meaning ?? ' ',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: Aura.ink),
                    ),
                    const SizedBox(height: 3),
                    Text(facts, style: const TextStyle(fontSize: 14, color: Aura.ink)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: AuraButton(aura: aura, label: 'Listen', icon: Qalam.play, wide: true, onPressed: onPlay),
                  ),
                  const SizedBox(width: AppSpace.gap),
                  Expanded(child: _PlateButton(icon: Qalam.mushaf, label: 'Page $first', onTap: onMushaf)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.gap),
        PillSegments<SurahView>(
          colors: colors,
          options: const {SurahView.meaning: 'Meaning', SurahView.words: 'Word by word', SurahView.arabic: 'Arabic'},
          selected: view,
          onSelected: ref.read(surahViewProvider.notifier).show,
        ),
        if (place != null && length != null && place! <= length!) ...[
          const SizedBox(height: AppSpace.gap),
          GlassChoice(
            colors: colors,
            radius: 24,
            padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
            onTap: onPlace,
            child: Row(
              children: [
                QalamIcon(Qalam.bookmark, size: 20, color: colors.foreground, nuqta: aura.mid),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Go on from ayah $place',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: colors.foreground),
                  ),
                ),
                Icon(Qalam.arrowRight, size: 19, color: colors.foreground),
              ],
            ),
          ),
        ],
        if (missing) ...[
          const SizedBox(height: AppSpace.gap),
          AppCard(
            colors: colors,
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'The ${language.englishName} meaning is fetched once, then kept on this phone. '
                    'It could not be fetched now.',
                    style: TextStyle(fontSize: 14, height: 1.35, color: colors.foreground),
                  ),
                ),
                TextButton(onPressed: () => ref.invalidate(needed!), child: const Text('Try again')),
              ],
            ),
          ),
        ],
        // Al-Fatihah has it as its first ayah, and At-Tawbah opens without it.
        if (surah != 1 && surah != 9)
          Padding(
            padding: const EdgeInsets.only(top: 26, bottom: 20),
            child: Center(
              child: Semantics(
                label: 'بسم الله الرحمن الرحيم',
                child: SizedBox(
                  height: 38,
                  child: basmala == null ? null : HeadingInkView(ink: basmala, color: colors.foreground),
                ),
              ),
            ),
          )
        else
          const SizedBox(height: 14),
      ]),
    );
  }
}

/// A frosted capsule beside a card's main button.
class _PlateButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _PlateButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        child: Springy(
          radius: AppRadius.pill,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: GlassPlate(
              radius: AppRadius.pill,
              frost: 0.5,
              padding: const EdgeInsets.fromLTRB(20, 6, 7, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: Aura.ink),
                    ),
                  ),
                  AuraKnob(icon, size: 42),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Where the mushaf turns its page.
class _PageLine extends StatelessWidget {
  final AppColors colors;
  final int page;
  const _PageLine({required this.colors, required this.page});

  @override
  Widget build(BuildContext context) {
    final line = Expanded(child: Container(height: 1, color: colors.foreground.withValues(alpha: 0.14)));
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 18),
      child: Row(
        children: [
          line,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'Page $page  ·  Juz ${juzForPage(page)}',
              style: AppText.eyebrow(colors.foreground.withValues(alpha: 0.72)).copyWith(fontSize: 12),
            ),
          ),
          line,
        ],
      ),
    );
  }
}

/// What to read next.
class _After extends StatelessWidget {
  final AppColors colors;
  final int surah;
  final ValueChanged<int> onSurah;
  const _After({required this.colors, required this.surah, required this.onSurah});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (surah < 114)
              AuraCard(
                aura: auraOfSurah(surah + 1),
                core: const AuraCore(at: Alignment(1.1, 0), width: 0.42, height: 0.7),
                padding: const EdgeInsets.fromLTRB(20, 18, 18, 18),
                onTap: () => onSurah(surah + 1),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Next surah', style: AppText.eyebrow(Aura.ink).copyWith(fontSize: 13)),
                          const SizedBox(height: 2),
                          Text(SURAH_NAMES[surah + 1]!.englishName, style: AppText.display(Aura.ink, size: 24)),
                        ],
                      ),
                    ),
                    AuraKnob(Qalam.arrowRight, size: 46, aura: auraOfSurah(surah + 1)),
                  ],
                ),
              ),
            if (surah > 1)
              TextButton.icon(
                onPressed: () => onSurah(surah - 1),
                icon: const Icon(Qalam.arrowLeft, size: 18),
                label: Text('Back to ${SURAH_NAMES[surah - 1]!.englishName}'),
              ),
          ],
        ),
      );
}

/// Back, where you are, and options, each on its own glass.
class _TopBar extends StatelessWidget {
  final AppColors colors;
  final int surah;
  final SurahText? text;
  final ValueNotifier<int> at;
  final ValueNotifier<bool> past;
  final ValueNotifier<bool> shown;
  final VoidCallback onTitle;

  const _TopBar({
    required this.colors,
    required this.surah,
    required this.text,
    required this.at,
    required this.past,
    required this.shown,
    required this.onTitle,
  });

  Widget _round(IconData icon, String tooltip, VoidCallback onPressed) => SizedBox.square(
        dimension: 48,
        child: GlassPanel(
          colors: colors,
          padding: EdgeInsets.zero,
          child: IconButton(
            tooltip: tooltip,
            onPressed: onPressed,
            icon: Icon(icon, size: 21, color: colors.foreground),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([at, past, shown]),
        builder: (context, _) {
          final titled = past.value && text != null;
          final ayah = at.value;
          return AnimatedSlide(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            offset: shown.value ? Offset.zero : const Offset(0, -2.4),
            child: Row(
              children: [
                _round(Qalam.arrowLeft, 'Back', () => Navigator.of(context).maybePop()),
                Expanded(
                  child: Center(
                    child: AnimatedScale(
                      scale: titled ? 1 : 0.8,
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutBack,
                      child: AnimatedOpacity(
                        opacity: titled ? 1 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: IgnorePointer(
                          ignoring: !titled,
                          child: ExcludeSemantics(
                            excluding: !titled,
                            child: GestureDetector(
                              onTap: onTitle,
                              child: GlassPanel(
                                colors: colors,
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                                // The bar keeps its height, however large the text.
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        SURAH_NAMES[surah]!.englishName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppText.title(colors.foreground, size: 15),
                                      ),
                                      if (titled)
                                        Text(
                                          'Ayah $ayah  ·  Page ${text!.pageOf(min(ayah, text!.length))}',
                                          style: TextStyle(
                                              fontSize: 12.5, color: colors.foreground.withValues(alpha: 0.75)),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                _round(Qalam.tune, 'Reading options', () => showSurahOptions(context)),
              ],
            ),
          );
        },
      );
}

/// The player. Quiet until something is played, then it carries the ayah, a
/// wave that runs its length, and the controls.
class _Dock extends ConsumerWidget {
  final AppColors colors;
  final Aura aura;
  final int surah;
  final ValueNotifier<int> at;
  final ValueNotifier<bool> shown;
  final ValueChanged<int> onPlay;
  final VoidCallback onStop;
  final ValueChanged<int> onFind;

  const _Dock({
    required this.colors,
    required this.aura,
    required this.surah,
    required this.at,
    required this.shown,
    required this.onPlay,
    required this.onStop,
    required this.onFind,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = ref.watch(audioPlayerProvider.select((s) => s.currentVerseKey));
    final on = key != null && key.startsWith('$surah:');
    return ValueListenableBuilder(
      valueListenable: shown,
      builder: (context, shown, child) => AnimatedSlide(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        // It stays while something is being recited.
        offset: shown || on ? Offset.zero : const Offset(0, 2.2),
        child: child,
      ),
      child: GlassPanel(
        colors: colors,
        radius: 34,
        padding: const EdgeInsets.all(8),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          alignment: Alignment.bottomCenter,
          child: on
              ? PlayerControls(
                  colors: colors,
                  aura: aura,
                  title: 'Ayah ${key.split(':').last}',
                  whole: 'the surah',
                  onTitle: () => onFind(int.parse(key.split(':').last)),
                  onStop: onStop,
                )
              : _quiet(ref),
        ),
      ),
    );
  }

  Widget _quiet(WidgetRef ref) {
    final reciter = ref.watch(audioPlayerProvider.select((s) => s.reciter.name));
    return ValueListenableBuilder(
      valueListenable: at,
      builder: (context, at, _) => Row(
        children: [
          OrbButton(aura: aura, icon: Qalam.play, label: 'Listen from ayah $at', onTap: () => onPlay(at)),
          const SizedBox(width: 12),
          Expanded(
            child: BarWords(colors: colors, title: at == 1 ? 'Listen' : 'Listen from ayah $at', subtitle: reciter),
          ),
          IconButton(
            tooltip: 'Reciter and speed',
            onPressed: () => showSurahOptions(context),
            icon: Icon(Qalam.headphones, size: 22, color: colors.foreground),
          ),
        ],
      ),
    );
  }
}

/// A thread down the side with a nuqta where you are. Drawn along it, the
/// ayahs run by.
class _Thread extends StatefulWidget {
  final AppColors colors;
  final Aura aura;
  final ValueNotifier<int> at;
  final int length;
  final ValueChanged<int> onAyah;

  const _Thread({
    required this.colors,
    required this.aura,
    required this.at,
    required this.length,
    required this.onAyah,
  });

  @override
  State<_Thread> createState() => _ThreadState();
}

class _ThreadState extends State<_Thread> {
  static const _width = 24.0;
  int? _held;

  void _hold(double y, double height) {
    final ayah = 1 + ((y / height).clamp(0.0, 1.0) * (widget.length - 1)).round();
    if (ayah == _held) return;
    HapticFeedback.selectionClick();
    setState(() => _held = ayah);
    widget.onAyah(ayah);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => ValueListenableBuilder(
          valueListenable: widget.at,
          builder: (context, at, _) {
            final ayah = _held ?? at;
            final y = (ayah - 1) / (widget.length - 1) * box.maxHeight;
            return Semantics(
              slider: true,
              label: 'Ayah',
              value: '$ayah of ${widget.length}',
              increasedValue: '${min(widget.length, ayah + 1)} of ${widget.length}',
              decreasedValue: '${max(1, ayah - 1)} of ${widget.length}',
              onIncrease: () => widget.onAyah(min(widget.length, ayah + 1)),
              onDecrease: () => widget.onAyah(max(1, ayah - 1)),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onVerticalDragStart: (d) => _hold(d.localPosition.dy, box.maxHeight),
                    onVerticalDragUpdate: (d) => _hold(d.localPosition.dy, box.maxHeight),
                    onVerticalDragEnd: (_) => setState(() => _held = null),
                    onVerticalDragCancel: () => setState(() => _held = null),
                    child: CustomPaint(
                      size: Size(_width, box.maxHeight),
                      painter: _ThreadPainter(y, widget.colors.foreground, widget.aura.mid, _held != null),
                    ),
                  ),
                  if (_held != null)
                    Positioned(
                      right: _width + 10,
                      top: y - 34,
                      child: IgnorePointer(
                        child: AuraOrb(
                          aura: widget.aura,
                          size: 68,
                          child: Text(
                            '$ayah',
                            textScaler: TextScaler.noScaling,
                            style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w600, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      );
}

class _ThreadPainter extends CustomPainter {
  final double y;
  final Color line;
  final Color nuqta;
  final bool held;
  const _ThreadPainter(this.y, this.line, this.nuqta, this.held);

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width - 9;
    final paint = Paint()
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(x, y), Offset(x, size.height), paint..color = line.withValues(alpha: 0.16));
    canvas.drawLine(Offset(x, 0), Offset(x, y), paint..color = nuqta.withValues(alpha: 0.75));
    final r = held ? 9.0 : 6.5;
    canvas.drawPath(
      Path()
        ..moveTo(x, y - r)
        ..lineTo(x + r, y)
        ..lineTo(x, y + r)
        ..lineTo(x - r, y)
        ..close(),
      Paint()..color = nuqta,
    );
  }

  @override
  bool shouldRepaint(_ThreadPainter old) => old.y != y || old.line != line || old.nuqta != nuqta || old.held != held;
}

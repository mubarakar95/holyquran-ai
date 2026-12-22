import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/quran_types.dart';
import '../../core/models/recitation.dart';
import '../../core/services/ask_service.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_tab_provider.dart';
import '../../providers/audio_player_provider.dart';
import '../../providers/gemini_toast_provider.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/recite_provider.dart';
import '../../providers/settings_provider.dart';
import '../ask/ask_screen.dart';
import '../common/gemini_toast_widget.dart';
import '../explore/explore_screen.dart';
import '../mushaf/ayah_sheet_widget.dart';
import '../mushaf/reader_screen.dart';
import '../practice/practice_screen.dart';
import '../profile/profile_screen.dart';
import 'floating_tab_bar.dart';
import 'tab_stage.dart';

/// The tabs, plus what must stay alive whichever one is showing: the audio
/// player's ayah list, keyboard shortcuts, the ayah sheet and toasts.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final FocusNode _keyboardFocusNode = FocusNode();

  /// The tab bar draws in while a page is scrolled down, and out again on the
  /// way up.
  bool _compact = false;

  bool _shrinkBar(UserScrollNotification n) {
    if (n.metrics.axis != Axis.vertical || n.direction == ScrollDirection.idle) return false;
    final compact = n.direction == ScrollDirection.reverse;
    if (compact != _compact) setState(() => _compact = compact);
    return false;
  }

  @override
  void dispose() {
    _keyboardFocusNode.dispose();
    super.dispose();
  }

  void _handleKey(KeyEvent event) {
    // Elsewhere these keys belong to text fields.
    if (event is! KeyDownEvent || ref.read(appTabProvider) != AppTab.mushaf) return;

    final audio = ref.read(audioPlayerProvider);
    final audioNotifier = ref.read(audioPlayerProvider.notifier);

    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      ref.read(quranPageProvider.notifier).nextPage();
    } else if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      ref.read(quranPageProvider.notifier).prevPage();
    } else if (event.logicalKey == LogicalKeyboardKey.space) {
      if (audio.isPlaying) {
        audioNotifier.pause();
      } else {
        audioNotifier.resume();
      }
    } else if (event.logicalKey == LogicalKeyboardKey.keyW || event.logicalKey == LogicalKeyboardKey.arrowDown) {
      audioNotifier.nextAyah();
    } else if (event.logicalKey == LogicalKeyboardKey.keyS || event.logicalKey == LogicalKeyboardKey.arrowUp) {
      audioNotifier.prevAyah();
    } else if (event.logicalKey == LogicalKeyboardKey.keyR) {
      final nextRepeat = audio.repeatMode == QuranRepeatMode.none
          ? QuranRepeatMode.ayah
          : audio.repeatMode == QuranRepeatMode.ayah
              ? QuranRepeatMode.page
              : QuranRepeatMode.none;
      audioNotifier.setRepeatMode(nextRepeat);
    } else if (event.logicalKey == LogicalKeyboardKey.keyP) {
      const speeds = [1.0, 1.25, 1.5, 2.0];
      final currentSpeed =
          audio.audioMode == AudioMode.translation ? audio.malayalamPlaybackRate : audio.arabicPlaybackRate;
      final idx = speeds.indexOf(currentSpeed);
      final nextSpeed = speeds[(idx + 1) % speeds.length];
      if (audio.audioMode == AudioMode.translation) {
        audioNotifier.setMalayalamSpeed(nextSpeed);
      } else {
        audioNotifier.setArabicSpeed(nextSpeed);
      }
    } else if (event.logicalKey == LogicalKeyboardKey.keyE) {
      const modes = [AudioMode.arabic, AudioMode.translation, AudioMode.both];
      final idx = modes.indexOf(audio.audioMode);
      if (ref.read(settingsProvider).language.audio != null) {
        audioNotifier.setAudioMode(modes[(idx + 1) % modes.length]);
      }
    }
  }

  /// Keeps the player's ayah list matched to the open page.
  void _feedAudioAyahs(int currentPage) {
    // Instant local QVP page ayahs for offline audio player availability (deduplicated by verseKey)
    ref.watch(qvpPageProvider(currentPage)).whenData((pageData) {
      final seen = <String>{};
      final ayahs = <AyahInfo>[];
      for (final a in pageData.ayahs) {
        final vk = '${a.surah}:${a.ayah}';
        if (seen.add(vk)) {
          ayahs.add(AyahInfo(
            number: a.ayah,
            text: '',
            numberInSurah: a.ayah,
            juz: 1,
            manzil: 1,
            ruku: 1,
            hizbQuarter: a.rubuAlHizb,
            sajda: false,
            surah: SurahInfo(
              number: a.surah,
              name: '',
              englishName: '',
              englishNameTranslation: '',
              numberOfAyahs: a.ayah,
              revelationType: '',
            ),
          ));
        }
      }
      if (ayahs.isNotEmpty) {
        ref.read(audioPlayerProvider.notifier).setAyahs(ayahs);
      }
    });

    // Also update audio player when online Uthmani data arrives
    ref.watch(uthmaniPageProvider(currentPage)).whenData((pageData) {
      if (pageData.ayahs.isNotEmpty) {
        ref.read(audioPlayerProvider.notifier).setAyahs(pageData.ayahs);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentPage = ref.watch(quranPageProvider.select((s) => s.currentPage));
    final isFullScreen = ref.watch(quranPageProvider.select((s) => s.isFullScreen));
    final sheetKey = ref.watch(quranPageProvider.select((s) => s.activeAyahSheetKey));
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
    final tab = ref.watch(appTabProvider);
    final listening = ref.watch(listeningProvider);

    _feedAudioAyahs(currentPage);

    ref.listen(audioPlayerProvider.select((s) => s.isPlaying), (_, playing) {
      if (playing) ref.read(listeningProvider.notifier).state = true;
    });

    // The bars come back whenever the reader is left.
    ref.listen(appTabProvider, (_, next) {
      if (next != AppTab.mushaf) ref.read(quranPageProvider.notifier).setFullScreen(false);
    });

    final tabs = [
      for (final t in AppTab.values)
        if (t != AppTab.ask || AskService.enabled) t,
    ];
    final reading = tab == AppTab.mushaf;
    final swipeWords = ref.watch(quranPageProvider.select((s) => s.showSwipeWBW));
    final reciting = ref.watch(readerRecitationProvider.select((s) => s.status != ReciteStatus.off));
    // The player and the recitation panel take the tab bar's place.
    final panel = reading && (listening || reciting);
    final barHidden = reading && isFullScreen && !swipeWords;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.overlayStyle(colors),
      child: KeyboardListener(
        focusNode: _keyboardFocusNode,
        autofocus: true,
        onKeyEvent: _handleKey,
        child: Stack(
          children: [
            Scaffold(
              extendBody: true,
              backgroundColor: colors.background,
              body: NotificationListener<UserScrollNotification>(
                onNotification: _shrinkBar,
                child: TabStage(
                  index: tab.index,
                  still: AppTab.mushaf.index,
                  children: [
                    const PracticeScreen(),
                    const ExploreScreen(),
                    // Built only while showing, so its word popup closes with it.
                    reading ? const ReaderScreen() : const SizedBox.shrink(),
                    AskService.enabled ? const AskScreen() : const SizedBox.shrink(),
                    const ProfileScreen(),
                  ],
                ),
              ),
              bottomNavigationBar: panel
                  ? null
                  : IgnorePointer(
                      ignoring: barHidden,
                      child: ExcludeSemantics(
                        excluding: barHidden,
                        child: AnimatedSlide(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                          offset: barHidden ? const Offset(0, 1.4) : Offset.zero,
                          child: FloatingTabBar(
                            colors: colors,
                            tabs: tabs,
                            selected: tab,
                            compact: _compact && !reading,
                            still: reading,
                            onSelected: (next) {
                              FocusManager.instance.primaryFocus?.unfocus();
                              setState(() => _compact = false);
                              ref.read(appTabProvider.notifier).state = next;
                            },
                          ),
                        ),
                      ),
                    ),
            ),

            // Ayah sheet and the tap-outside backdrop
            if (sheetKey != null) ...[
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => ref.read(quranPageProvider.notifier).openAyahSheet(null),
                  child: Container(color: Colors.black.withValues(alpha: 0.45)),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Material(
                  type: MaterialType.transparency,
                  child: AyahSheetWidget(
                    verseKey: sheetKey,
                    onClose: () => ref.read(quranPageProvider.notifier).openAyahSheet(null),
                  ),
                ),
              ),
            ],

            if (ref.watch(geminiToastProvider) != null)
              const Positioned(
                bottom: 110,
                left: 16,
                right: 16,
                child: Material(type: MaterialType.transparency, child: GeminiToastWidget()),
              ),
          ],
        ),
      ),
    );
  }
}

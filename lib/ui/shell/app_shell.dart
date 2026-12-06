import 'package:flutter/material.dart';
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
import '../recite/recite_host.dart';
import 'floating_tab_bar.dart';

/// The tabs, plus what must stay alive whichever one is showing: the audio
/// player's ayah list, keyboard shortcuts, the ayah sheet and toasts.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final FocusNode _keyboardFocusNode = FocusNode();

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
      final currentSpeed = audio.audioMode == AudioMode.malayalam
          ? audio.malayalamPlaybackRate
          : audio.arabicPlaybackRate;
      final idx = speeds.indexOf(currentSpeed);
      final nextSpeed = speeds[(idx + 1) % speeds.length];
      if (audio.audioMode == AudioMode.malayalam) {
        audioNotifier.setMalayalamSpeed(nextSpeed);
      } else {
        audioNotifier.setArabicSpeed(nextSpeed);
      }
    } else if (event.logicalKey == LogicalKeyboardKey.keyE) {
      const modes = [AudioMode.arabic, AudioMode.malayalam, AudioMode.both];
      final idx = modes.indexOf(audio.audioMode);
      audioNotifier.setAudioMode(modes[(idx + 1) % modes.length]);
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

  /// Keeps scrolled content from running into the clock.
  Widget _statusBarShade(BuildContext context, Color color) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: MediaQuery.paddingOf(context).top + 12,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color, color, color.withValues(alpha: 0)],
              stops: const [0, 0.75, 1],
            ),
          ),
        ),
      ),
    );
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
    final reciting = ref.watch(reciteProvider.select((s) => s.status != ReciteStatus.off));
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
            // Out of sight behind the app.
            const Positioned(left: 0, top: 0, child: ReciteHost()),
            Scaffold(
              extendBody: true,
              backgroundColor: colors.background,
              body: Stack(
                children: [
                  Positioned.fill(
                    child: IndexedStack(
                      index: tab.index,
                      children: [
                        const ExploreScreen(),
                        const PracticeScreen(),
                        // Built only while showing, so its word popup closes with it.
                        reading ? const ReaderScreen() : const SizedBox.shrink(),
                        AskService.enabled ? const AskScreen() : const SizedBox.shrink(),
                        const ProfileScreen(),
                      ],
                    ),
                  ),
                  if (!reading)
                    _statusBarShade(
                      context,
                      tab == AppTab.practice || tab == AppTab.you ? colors.wash : colors.background,
                    ),
                ],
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
                            onSelected: (next) {
                              FocusManager.instance.primaryFocus?.unfocus();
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

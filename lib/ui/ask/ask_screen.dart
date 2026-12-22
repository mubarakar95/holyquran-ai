import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/quran_types.dart';
import '../../core/services/ask_service.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_tab_provider.dart';
import '../../providers/ask_provider.dart';
import '../../providers/audio_player_provider.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/service_providers.dart';
import '../../providers/settings_provider.dart';
import '../../providers/surah_provider.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../common/gemini_key_dialog.dart';
import '../common/light.dart';
import '../common/motion.dart';
import '../common/qalam.dart';
import 'answer_view.dart';
import 'ask_bar.dart';
import 'surah_ring.dart';

/// Questions to begin with, all from the set the service is tested on
/// (`ai/evals/questions.json`).
const _starters = [
  (Qalam.target, AppTint.fresh, 'Patience', 'What does the Quran say about steadfastness and patience?'),
  (Qalam.hifz, AppTint.plum, 'Parents', 'What does the Quran say about kindness to parents?'),
  (Qalam.moon, AppTint.older, 'Ease', 'Where is it said that with hardship comes ease?'),
  (Qalam.ask, AppTint.recent, 'Luqman', 'What did Luqman advise his son?'),
  (Qalam.give, AppTint.plum, 'Mercy', "What does the Quran say about despairing of Allah's mercy?"),
  (Qalam.ornament, AppTint.recent, 'The bee', 'What does the Quran say about the bee?'),
];

/// Ask what the Quran says. An answer names the ayahs it rests on and shows
/// them, written as in the mushaf.
class AskScreen extends ConsumerStatefulWidget {
  const AskScreen({super.key});

  @override
  ConsumerState<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends ConsumerState<AskScreen> {
  static const _aura = Aura.sky;

  final _question = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  late final AudioPlayerNotifier _player = ref.read(audioPlayerProvider.notifier);
  bool _heard = false;
  bool _allAsked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // What was being heard belongs to this tab.
    if (!TabShowing.of(context)) Future.microtask(_hush);
  }

  @override
  void dispose() {
    if (_heard) {
      final player = _player;
      Future.microtask(() {
        if (!player.mounted) return;
        player.stop();
        player.leaveSurah();
      });
    }
    _question.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // ── Asking ───────────────────────────────────────────────────────────────

  void _ask([String? starter]) {
    final question = starter ?? _question.text;
    if (question.trim().length < AskNotifier.shortest) return;
    _focus.unfocus();
    _hush();
    _question.clear();
    ref.read(askProvider.notifier).ask(question);
    _toTop();
  }

  /// Gives the question back to be put another way.
  void _stop() {
    final question = ref.read(askProvider).question ?? '';
    ref.read(askProvider.notifier).clear();
    _question.value = TextEditingValue(text: question, selection: TextSelection.collapsed(offset: question.length));
  }

  void _clear() {
    _hush();
    ref.read(askProvider.notifier).clear();
    _toTop();
  }

  void _open(Asked asked) {
    HapticFeedback.selectionClick();
    ref.read(askProvider.notifier).open(asked);
    _toTop();
  }

  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _forget() {
    final asked = ref.read(askedProvider);
    final notifier = ref.read(askedProvider.notifier);
    notifier.put(const []);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
      content: const Text('Earlier questions cleared'),
      action: SnackBarAction(label: 'Undo', onPressed: () => notifier.put(asked)),
    ));
  }

  // ── Listening ────────────────────────────────────────────────────────────

  void _hush() {
    if (!_heard || !mounted) return;
    _heard = false;
    _player.stop();
    ref.read(listeningProvider.notifier).state = false;
    _player.leaveSurah();
  }

  /// The cited ayahs, for the player to go through in order.
  Future<(List<AyahInfo>, Map<String, int>)?> _cited() async {
    final answer = ref.read(askProvider).answer;
    if (answer == null) return null;
    final queue = <AyahInfo>[];
    final pages = <String, int>{};
    for (final ayah in answer.ayahs) {
      final text = await ref.read(surahTextProvider(surahOf(ayah.key)).future);
      queue.add(text.queue[ayahOf(ayah.key) - 1]);
      pages[ayah.key] = text.pageOf(ayahOf(ayah.key));
    }
    if (!mounted || ref.read(askProvider).answer != answer) return null;
    // A drill may have left one ayah repeating.
    if (ref.read(audioPlayerProvider).repeatMode != QuranRepeatMode.none) _player.setRepeatMode(QuranRepeatMode.none);
    _heard = true;
    return (queue, pages);
  }

  Future<void> _play(String verseKey) async {
    if (await _cited() case (final queue, final pages)) await _player.playSurah(queue, pages, verseKey);
  }

  Future<void> _playWord(String verseKey, int word) async {
    if (await _cited() case (final queue, final pages)) {
      _player.useSurah(queue, pages);
      await _player.seekToWord(verseKey, word);
    }
  }

  Future<void> _openInMushaf(String verseKey) async {
    final pages = await ref.read(quranDataServiceProvider).loadVersePageMap();
    final page = pages[verseKey];
    if (page == null || !mounted) return;
    _hush();
    final mushaf = ref.read(quranPageProvider.notifier);
    ref.read(appTabProvider.notifier).state = AppTab.mushaf;
    mushaf.goToPage(page);
    mushaf.openAyahSheet(verseKey);
  }

  // ── The page ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final colors = AppColors.fromMode(settings.theme);
    final hasKey = settings.geminiApiKey.isNotEmpty;
    final state = ref.watch(askProvider);
    final answer = state.answer;
    final padding = MediaQuery.paddingOf(context);
    final resting = state.question == null;
    void changeKey() => GeminiKeyDialog.show(context, ref, audioSync: false);

    return PageWash(
      aura: _aura,
      shade: true,
      colors: colors,
      child: Stack(
        children: [
          Positioned.fill(
            // Gone by the middle of the bar, so that no words show between it and
            // the tab bar.
            child: FadeFoot(
                clear: hasKey ? padding.bottom + 30 : 0,
                child: ListView(
                  controller: _scroll,
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  // Clears the bar for the question, and the tab bar under it.
                  padding: EdgeInsets.fromLTRB(
                    AppSpace.gutter,
                    padding.top + 14,
                    AppSpace.gutter,
                    padding.bottom + (hasKey ? 90 : 24),
                  ),
                  children: [
                    Reveal(
                      child: ScreenTitle(
                        colors: colors,
                        title: 'Ask the Quran',
                        trailing: !resting
                            ? _RoundButton(colors: colors, icon: Qalam.add, tooltip: 'New question', onPressed: _clear)
                            : hasKey
                                ? _RoundButton(
                                    colors: colors, icon: Qalam.key, tooltip: 'Gemini key', onPressed: changeKey)
                                : null,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (answer != null && answer.found)
                      AnswerView(
                        key: ObjectKey(answer),
                        colors: colors,
                        aura: _aura,
                        question: state.question!,
                        answer: answer,
                        onPlay: _play,
                        onWord: _playWord,
                        onStop: _hush,
                        onMushaf: _openInMushaf,
                        onNew: _clear,
                      )
                    else ...[
                      Reveal(order: 1, child: _Heart(aura: _aura, state: state)),
                      const SizedBox(height: AppSpace.gap),
                      if (state.error case final error?)
                        _Failed(
                          colors: colors,
                          aura: _aura,
                          message: error,
                          onAgain: ref.read(askProvider.notifier).again,
                          onKey: changeKey,
                        ),
                      if (answer != null) _Declined(colors: colors, answer: answer),
                      if (resting && !hasKey) Reveal(order: 2, child: _NeedsKey(colors: colors, onAdd: changeKey)),
                      if (hasKey && !state.running && state.error == null) ..._starts(colors),
                      if (resting) ..._earlier(colors),
                    ],
                  ],
                )),
          ),
          if (hasKey)
            Positioned(
              left: AppSpace.gutter,
              right: AppSpace.gutter,
              bottom: padding.bottom + 8,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: AskBar(
                    colors: colors,
                    aura: _aura,
                    question: _question,
                    focus: _focus,
                    running: state.running,
                    onAsk: _ask,
                    onStop: _stop,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _starts(AppColors colors) {
    // One beside another only where a long word still fits.
    final across = MediaQuery.sizeOf(context).width / 2 < MediaQuery.textScalerOf(context).scale(150) ? 1 : 2;
    return [
      // Said before a starter is pressed, which asks at once.
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 12),
        child: Text(
          'Your question and key go to the AI service and to Google Gemini.',
          style: TextStyle(fontSize: 13, height: 1.35, color: colors.foreground.withValues(alpha: 0.8)),
        ),
      ),
      for (var i = 0; i < _starters.length; i += across)
        Reveal(
          order: 2 + i ~/ across,
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.gap),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (j, (icon, tint, theme, question)) in _starters.skip(i).take(across).indexed) ...[
                    if (j > 0) const SizedBox(width: AppSpace.gap),
                    Expanded(
                      child: _Starter(
                        colors: colors,
                        icon: icon,
                        tint: tint,
                        theme: theme,
                        question: question,
                        onTap: () => _ask(question),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
    ];
  }

  List<Widget> _earlier(AppColors colors) {
    final asked = ref.watch(askedProvider);
    if (asked.isEmpty) return const [];
    const few = 4;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 20, 0, 4),
        child: Row(
          children: [
            Expanded(child: Text('Asked before', style: AppText.title(colors.foreground))),
            TextButton(onPressed: _forget, child: const Text('Clear')),
          ],
        ),
      ),
      AppGroup(
        colors: colors,
        children: [
          for (final one in _allAsked ? asked : asked.take(few))
            AppRow(
              colors: colors,
              icon: Qalam.ask,
              tint: AppTint.older,
              title: one.question.length > 90 ? '${one.question.substring(0, 88)}…' : one.question,
              subtitle: '${count(one.answer.ayahs.length, 'ayah')}  ·  ${_when(one.at)}',
              onTap: () => _open(one),
            ),
        ],
      ),
      if (asked.length > few && !_allAsked)
        Center(
          child: TextButton(
            onPressed: () => setState(() => _allAsked = true),
            child: Text('Show all ${asked.length}'),
          ),
        ),
    ];
  }

  static String _when(DateTime at) {
    final now = DateTime.now();
    final days = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(at.year, at.month, at.day)).inDays;
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return switch (days) { <= 0 => 'Today', 1 => 'Yesterday', _ => '${at.day} ${months[at.month - 1]}' };
  }
}

/// The ring of surahs, waiting for a question or being searched.
class _Heart extends StatelessWidget {
  final Aura aura;
  final AskState state;
  const _Heart({required this.aura, required this.state});

  static const _ring = 176.0;

  @override
  Widget build(BuildContext context) {
    final question = state.question;
    final searches = state.searches;
    final moves = Ambient.moves(context);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          question ?? 'Every answer shows its ayahs',
          textAlign: TextAlign.center,
          style: AppText.display(Aura.ink, size: (question?.length ?? 0) > 90 ? 18 : 24),
        ),
        if (question == null)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'One question, all 114 surahs.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, height: 1.35, fontWeight: FontWeight.w500, color: Aura.ink),
            ),
          ),
        if (state.running)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                searches.isEmpty ? 'Reading your question' : 'Looking for “${searches.last}”',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                  color: Aura.ink,
                ),
              ),
            ),
          ),
      ],
    );
    return AuraCard(
      aura: aura,
      core: const AuraSpot(y: 20 + _ring / 2, size: Size.square(104)),
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: SurahRing(
              size: _ring,
              searching: state.running,
              child: const QalamIcon(Qalam.spark, size: 44, color: Colors.white, nuqta: Aura.needle),
            ),
          ),
          const SizedBox(height: 16),
          if (moves)
            AnimatedSize(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: words,
            )
          else
            words,
        ],
      ),
    );
  }
}

class _Starter extends StatelessWidget {
  final AppColors colors;
  final IconData icon;
  final Color tint;
  final String theme;
  final String question;
  final VoidCallback onTap;

  const _Starter({
    required this.colors,
    required this.icon,
    required this.tint,
    required this.theme,
    required this.question,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        child: GlassChoice(
          colors: colors,
          radius: 26,
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconTile(icon, tint: tint, size: 34),
                  const SizedBox(width: 10),
                  Expanded(child: Text(theme, style: AppText.title(colors.foreground, size: 17))),
                ],
              ),
              const SizedBox(height: 9),
              Text(question, style: TextStyle(fontSize: 14, height: 1.35, color: colors.foreground)),
            ],
          ),
        ),
      );
}

/// What to do before the first question.
class _NeedsKey extends StatelessWidget {
  final AppColors colors;
  final VoidCallback onAdd;
  const _NeedsKey({required this.colors, required this.onAdd});

  @override
  Widget build(BuildContext context) => AppCard(
        colors: colors,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Add your Gemini key first', style: AppText.title(colors.foreground)),
            const SizedBox(height: 6),
            Text(
              'Answers are written by Google Gemini with your own key. You can get one free from Google AI Studio.',
              style: TextStyle(fontSize: 15.5, height: 1.45, color: colors.foreground),
            ),
            const SizedBox(height: 16),
            AuraButton(aura: Aura.sky, label: 'Add Gemini key', icon: Qalam.key, wide: true, onPressed: onAdd),
            const SizedBox(height: 14),
            Text(
              'The key is saved on this device. It is sent with each question to the AI service and to Google Gemini.',
              style: TextStyle(fontSize: 13, height: 1.35, color: colors.foreground.withValues(alpha: 0.8)),
            ),
          ],
        ),
      );
}

class _Failed extends StatelessWidget {
  final AppColors colors;
  final Aura aura;
  final String message;
  final VoidCallback onAgain;
  final VoidCallback onKey;

  const _Failed({
    required this.colors,
    required this.aura,
    required this.message,
    required this.onAgain,
    required this.onKey,
  });

  @override
  Widget build(BuildContext context) => AppCard(
        colors: colors,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(message, style: TextStyle(fontSize: 16.5, height: 1.42, color: colors.foreground)),
            ),
            const SizedBox(height: 16),
            AuraButton(aura: aura, label: 'Try again', icon: Qalam.replay, wide: true, onPressed: onAgain),
            const SizedBox(height: 4),
            TextButton(onPressed: onKey, child: const Text('Check your Gemini key')),
          ],
        ),
      );
}

/// A question that has no answer here: a ruling, another subject, or nothing
/// found.
class _Declined extends StatelessWidget {
  final AppColors colors;
  final AskAnswer answer;
  const _Declined({required this.colors, required this.answer});

  @override
  Widget build(BuildContext context) {
    final (icon, title) = switch (answer.kind) {
      'ruling' => (Qalam.you, 'A question for a scholar'),
      'off_topic' => (Qalam.mushaf, 'Only about the Quran'),
      _ => (Qalam.search, 'No ayahs found'),
    };
    return AppCard(
      colors: colors,
      padding: const EdgeInsets.fromLTRB(16, 18, 20, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(icon, tint: AppTint.recent, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.title(colors.foreground, size: 18)),
                const SizedBox(height: 5),
                Text(answer.message, style: TextStyle(fontSize: 15.5, height: 1.45, color: colors.foreground)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  final AppColors colors;
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  const _RoundButton({required this.colors, required this.icon, required this.tooltip, required this.onPressed});

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: 46,
        child: GlassPanel(
          colors: colors,
          padding: EdgeInsets.zero,
          child: IconButton(
            padding: EdgeInsets.zero,
            tooltip: tooltip,
            onPressed: onPressed,
            icon: QalamIcon(icon, size: 23, color: colors.foreground, nuqta: Aura.sky.mid),
          ),
        ),
      );
}

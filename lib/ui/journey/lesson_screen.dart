import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/journey/curriculum.dart';
import '../../core/journey/exercises.dart';
import '../../core/journey/recitation_score.dart';
import '../../core/journey/training.dart';
import '../../core/models/recitation.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/journey_provider.dart';
import '../../providers/recite_provider.dart';
import '../../providers/tajweed_provider.dart';
import '../tajweed/tajweed_hints_view.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../practice/track_look.dart';
import 'listen_view.dart';
import '../common/qalam.dart';
import '../common/motion.dart';

const _arabicStyle = TextStyle(fontFamily: 'Amiri', fontSize: 26, height: 1.9);

/// A recited range counts as right from this share of clean words.
const _recitedWell = 0.8;

/// Runs one short lesson: a handful of exercises, then the result.
class LessonScreen extends ConsumerStatefulWidget {
  final JourneyNode node;

  const LessonScreen({super.key, required this.node});

  @override
  ConsumerState<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends ConsumerState<LessonScreen> with WidgetsBindingObserver {
  late final ReciteController _recite;

  /// The lesson keeps the colour of the card it was opened from.
  late final Aura _aura = Track.of(ref.read(journeyProvider).mastery[widget.node.id]).aura;

  List<Exercise>? _exercises;
  int? _startLevel;
  int _index = 0;
  bool _checked = false;
  bool _wasRight = false;
  bool _finished = false;
  JourneyNode? _upNext;

  // Answer being built for the current exercise.
  int? _picked;
  final List<String> _ordered = [];

  // The checker's verdict on the current recitation, once it is in.
  RecitationResult? _recited;
  bool _nothingHeard = false;

  // What the lesson adds up to.
  final List<({double score, double weight})> _results = [];
  int _questionsRight = 0;
  int _questions = 0;
  int _wordsClean = 0;
  int _wordsRecited = 0;
  int _recitesSkipped = 0;

  @override
  void initState() {
    super.initState();
    _recite = ref.read(reciteProvider.notifier);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The microphone never stays open behind another app.
    if (state == AppLifecycleState.paused) _recite.stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final recite = _recite;
    // Providers can't change while the tree is being taken down.
    Future.microtask(() {
      if (recite.mounted) recite.closeIf(ReciteSource.journey);
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
    final words = ref.watch(nodeWordsProvider(widget.node.id));
    final canRecite = ref.watch(reciteAvailableProvider);

    ref.listen(reciteProvider, (previous, next) {
      if (next.source != ReciteSource.journey || _checked) return;
      final exercise = _exercises == null || _finished ? null : _exercises![_index];
      if (exercise is! ReciteExercise) return;
      if (previous?.status != ReciteStatus.done && next.status == ReciteStatus.done) {
        _grade(exercise, next);
      }
    });

    return WashScaffold(
      aura: _aura,
      colors: colors,
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        foregroundColor: colors.foreground,
        elevation: 0,
        title: Text(widget.node.title, style: AppText.title(colors.foreground, size: 17)),
      ),
      body: words.when(
        loading: () => Center(child: CircularProgressIndicator(color: colors.accent)),
        error: (e, _) => _Message(
          colors: colors,
          title: 'This lesson could not be opened',
          body: 'The word data for ${widget.node.title} could not be read.',
        ),
        data: (data) {
          if (!data.isPlayable) {
            return _Message(
              colors: colors,
              title: 'Not ready yet',
              body: 'The word-by-word meanings for ${widget.node.title} are incomplete, '
                  'so this lesson has nothing to ask.',
            );
          }
          // Wait to know whether this phone can check recitation, so the
          // lesson is built once, with or without reciting.
          if (canRecite.isLoading) {
            return Center(child: CircularProgressIndicator(color: colors.accent));
          }
          _exercises ??= buildLesson(
            ayahs: data.ayahs,
            pool: data.pool,
            level: _level,
            recitation: canRecite.valueOrNull ?? false,
            listen: true,
            // Seeded by node and day, so going back to a lesson is not a
            // memory test of the previous shuffle.
            random: Random(widget.node.id.hashCode ^ DateTime.now().day),
          );
          final exercises = _exercises!;
          if (exercises.isEmpty) {
            return _Message(
              colors: colors,
              title: 'Not ready yet',
              body: 'There are too few words around ${widget.node.title} to build questions.',
            );
          }
          if (_finished) {
            return _Result(
              colors: colors,
              score: _lessonScore,
              heldBack: _lessonScore < weightedScore(_results),
              questionsRight: _questionsRight,
              questions: _questions,
              wordsClean: _wordsClean,
              wordsRecited: _wordsRecited,
              recitesSkipped: _recitesSkipped,
              next: _upNext,
              onNext: () => Navigator.of(context).pushReplacement(
                OpenRoute<void>(builder: (_) => LessonScreen(node: _upNext!)),
              ),
              onDone: () => Navigator.of(context).pop(),
            );
          }
          return _exerciseView(colors, exercises);
        },
      ),
    );
  }

  Widget _exerciseView(AppColors colors, List<Exercise> exercises) {
    final exercise = exercises[_index];
    final padding = MediaQuery.paddingOf(context);
    final reciting = exercise is ReciteExercise;
    return Column(
      children: [
        _Progress(colors: colors, aura: _aura, done: _index + (_checked ? 1 : 0), total: exercises.length),
        Expanded(
          child: RevealGroup(
            key: ValueKey(_index),
            child: FadeFoot(
                child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 16, AppSpace.gutter, 16),
              children: Reveal.all([
                Text(exercise.instruction, style: AppText.display(colors.foreground, size: 24)),
                const SizedBox(height: 20),
                switch (exercise) {
                  ChooseWordExercise e => _chooseWord(colors, e),
                  MatchMeaningExercise e => _matchMeaning(colors, e),
                  OrderWordsExercise e => _orderWords(colors, e),
                  ReciteExercise e => _reciteBody(colors, e),
                  ListenExercise e => ListenView(colors: colors, aura: _aura, ayahs: e.ayahs),
                },
              ]),
            )),
          ),
        ),
        if (exercise is ListenExercise)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 10, AppSpace.gutter, 10),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: () => _next(exercises.length), child: const Text("I'm ready")),
            ),
          )
        else if (reciting && !_checked)
          _SkipFooter(colors: colors, onSkip: () => _skipRecitation(exercises.length))
        else
          _Footer(
            colors: colors,
            checked: _checked,
            wasRight: _wasRight,
            canCheck: _canCheck(exercise),
            isLast: _index == exercises.length - 1,
            rightText: reciting ? 'Well recited' : 'Right',
            wrongText: reciting ? 'Some words to go over' : 'Not quite',
            detail: _recited == null
                ? null
                : '${_recited!.words - _recited!.marked.length} of ${_recited!.words} words clean'
                    '${_recited!.slips > _recited!.marked.length ? ', with extra words' : ''}',
            onCheck: () => _check(exercise),
            onNext: () => _next(exercises.length),
          ),
        SizedBox(height: padding.bottom + 8),
      ],
    );
  }

  // ── Exercise bodies ──────────────────────────────────────────────────────

  Widget _chooseWord(AppColors colors, ChooseWordExercise e) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuraCard(
          aura: _aura,
          core: const AuraInset(36),
          padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 40),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 6,
              children: [
                for (var i = 0; i < e.words.length; i++)
                  if (i == e.blankIndex)
                    _Blank(filled: _checked ? e.words[i] : null)
                  else
                    Text(e.words[i], style: _arabicStyle.copyWith(fontSize: 30, color: Colors.white)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        for (var i = 0; i < e.options.length; i++)
          _OptionTile(
            colors: colors,
            aura: _aura,
            text: e.options[i],
            arabic: true,
            selected: _picked == i,
            correct: _checked ? i == e.answerIndex : null,
            onTap: _checked ? null : () => setState(() => _picked = i),
          ),
      ],
    );
  }

  Widget _matchMeaning(AppColors colors, MatchMeaningExercise e) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuraCard(
          aura: _aura,
          core: const AuraInset(50),
          padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 52),
          child: Center(
            child: Text(
              e.arabic,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: _arabicStyle.copyWith(fontSize: 46, height: 1.6, color: Colors.white),
            ),
          ),
        ),
        const SizedBox(height: 20),
        for (var i = 0; i < e.options.length; i++)
          _OptionTile(
            colors: colors,
            aura: _aura,
            text: e.options[i],
            arabic: false,
            selected: _picked == i,
            correct: _checked ? i == e.answerIndex : null,
            onTap: _checked ? null : () => setState(() => _picked = i),
          ),
      ],
    );
  }

  Widget _orderWords(AppColors colors, OrderWordsExercise e) {
    final remaining = [...e.shuffled];
    for (final word in _ordered) {
      remaining.remove(word);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          colors: colors,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 80),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (_ordered.isEmpty)
                    Text(
                      'Tap the words below',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(color: colors.muted),
                    ),
                  for (final word in _ordered)
                    _WordChip(
                      colors: colors,
                      picked: _aura,
                      word: word,
                      onTap: _checked ? null : () => setState(() => _ordered.remove(word)),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Directionality(
          textDirection: TextDirection.rtl,
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final word in remaining)
                _WordChip(
                  colors: colors,
                  word: word,
                  onTap: _checked ? null : () => setState(() => _ordered.add(word)),
                ),
            ],
          ),
        ),
        if (_checked && !_wasRight) ...[
          const SizedBox(height: 20),
          Text('The order is', style: TextStyle(color: colors.muted, fontSize: 13)),
          const SizedBox(height: 8),
          Directionality(
            textDirection: TextDirection.rtl,
            child: Text(
              e.correct.join(' '),
              textAlign: TextAlign.center,
              style: _arabicStyle.copyWith(color: colors.foreground),
            ),
          ),
        ],
      ],
    );
  }

  Widget _reciteBody(AppColors colors, ReciteExercise e) {
    final take = ref.watch(reciteProvider);
    final live = take.source == ReciteSource.journey ? take : const RecitationState();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (e.cue != null) ...[
          Text('After this ayah', style: AppText.eyebrow(colors.muted)),
          const SizedBox(height: 8),
          AppCard(
            colors: colors,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: _AyahText(
              colors: colors,
              ayahs: [e.cue!],
              show: (_) => true,
              tint: (_) => colors.muted,
            ),
          ),
          const SizedBox(height: 16),
        ],
        AppCard(
          colors: colors,
          child: _AyahText(
            colors: colors,
            ayahs: e.ayahs,
            show: (word) =>
                e.mode == ReciteMode.readAlong || _recited != null || live.recited(word) || _mistaken(live, word),
            tint: (word) {
              if (_recited != null) {
                return _recited!.marked.contains(word) ? Colors.redAccent : colors.accent;
              }
              if (_mistaken(live, word)) return Colors.redAccent;
              if (live.recited(word)) return colors.accent;
              return colors.foreground;
            },
          ),
        ),
        const SizedBox(height: 28),
        if (!_checked)
          _MicControl(
            aura: _aura,
            status: live.status,
            error: live.status == ReciteStatus.failed ? live.error : null,
            nothingHeard: _nothingHeard,
            onStart: () => _startReciting(e),
            onStop: () => _recite.stop(),
          )
        else if (take.source == ReciteSource.journey && _recited != null)
          // Hints only: tajweed never changes the lesson's score, as the model can be wrong.
          TajweedHintsView(colors: colors),
      ],
    );
  }

  static bool _mistaken(RecitationState take, WordRef word) =>
      take.mistakes.values.any((m) => m.kind != 'added_word' && m.includes(word));

  double get _lessonScore => lessonScore(
        score: weightedScore(_results),
        level: _level,
        recitationSkipped: _recitesSkipped > 0,
      );

  /// The level the lesson began at; recording the result must not change it.
  int get _level => _startLevel ??= ref.read(journeyProvider).mastery[widget.node.id]?.level ?? 0;

  // ── Answering ────────────────────────────────────────────────────────────

  bool _canCheck(Exercise exercise) => switch (exercise) {
        ChooseWordExercise() || MatchMeaningExercise() => _picked != null,
        OrderWordsExercise e => _ordered.length == e.correct.length,
        // Reciting is checked by the checker, not by a button.
        ReciteExercise() || ListenExercise() => false,
      };

  void _check(Exercise exercise) {
    final right = switch (exercise) {
      ChooseWordExercise e => _picked == e.answerIndex,
      MatchMeaningExercise e => _picked == e.answerIndex,
      OrderWordsExercise e => _ordered.join(' ') == e.correct.join(' '),
      ReciteExercise() || ListenExercise() => false,
    };
    setState(() {
      _checked = true;
      _wasRight = right;
      _questions++;
      if (right) _questionsRight++;
      _results.add((score: right ? 1.0 : 0.0, weight: exercise.weight));
    });
  }

  Future<void> _startReciting(ReciteExercise e) async {
    setState(() => _nothingHeard = false);
    await _recite.start(
      surah: e.surah,
      fromAyah: e.fromAyah,
      toAyah: e.toAyah,
      source: ReciteSource.journey,
      tajweed: await ref.read(tajweedProvider.notifier).shouldRun(),
    );
  }

  void _grade(ReciteExercise exercise, RecitationState take) {
    final result = scoreRecitation(
      surah: exercise.surah,
      wordsPerAyah: exercise.wordsPerAyah,
      furthest: take.furthest,
      mistakes: take.mistakes.values,
    );
    if (!result.heardAnything) {
      // A silent take is a microphone or noise problem, not a wrong answer.
      setState(() => _nothingHeard = true);
      _recite.closeIf(ReciteSource.journey);
      return;
    }
    setState(() {
      _checked = true;
      _recited = result;
      _wasRight = result.score >= _recitedWell;
      _wordsRecited += result.words;
      _wordsClean += result.words - result.marked.length;
      _results.add((score: result.score, weight: exercise.weight));
    });
  }

  /// Moves past a recitation without counting it either way.
  void _skipRecitation(int total) {
    _recitesSkipped++;
    _recite.closeIf(ReciteSource.journey);
    _next(total);
  }

  void _next(int total) {
    _recite.closeIf(ReciteSource.journey);
    if (_index == total - 1) {
      // A lesson of skipped recitations alone still records its questions.
      if (_results.isNotEmpty) {
        ref.read(journeyProvider.notifier).recordLesson(widget.node.id, _lessonScore);
      }
      final next = ref.read(journeyProvider).today(DateTime.now()).next;
      setState(() {
        _finished = true;
        // A lesson that went badly is due again at once; let it rest first.
        _upNext = next?.id == widget.node.id ? null : next;
      });
      return;
    }
    setState(() {
      _index++;
      _checked = false;
      _wasRight = false;
      _picked = null;
      _ordered.clear();
      _recited = null;
      _nothingHeard = false;
    });
  }
}

// ── Pieces ─────────────────────────────────────────────────────────────────

/// Ayahs laid out right to left, word by word, each word shown or hidden and
/// tinted by the caller. Hidden words keep their width as a soft bar, so the
/// line does not jump as they appear.
class _AyahText extends StatelessWidget {
  final AppColors colors;
  final List<AyahWords> ayahs;
  final bool Function(WordRef word) show;
  final Color Function(WordRef word) tint;

  const _AyahText({
    required this.colors,
    required this.ayahs,
    required this.show,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final ayah in ayahs) ...[
            for (var w = 0; w < ayah.arabic.length; w++) _word(ayah.arabic[w], WordRef(ayah.surah, ayah.ayah, w + 1)),
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: colors.accent.withValues(alpha: 0.6), width: 1.2),
              ),
              child: Text(
                _arabicDigits(ayah.ayah),
                style: TextStyle(fontSize: 14, height: 1, color: colors.accent),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _word(String text, WordRef ref) {
    final style = _arabicStyle.copyWith(color: tint(ref));
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: show(ref)
          ? Text(text, key: const ValueKey(true), style: style)
          : Container(
              key: const ValueKey(false),
              decoration: BoxDecoration(
                color: colors.border.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(text, style: style.copyWith(color: Colors.transparent)),
            ),
    );
  }

  static String _arabicDigits(int n) =>
      n.toString().split('').map((d) => String.fromCharCode(0x0660 + int.parse(d))).join();
}

/// The microphone button and what the checker is doing.
class _MicControl extends StatelessWidget {
  final Aura aura;
  final ReciteStatus status;
  final String? error;
  final bool nothingHeard;
  final VoidCallback onStart;
  final VoidCallback onStop;

  const _MicControl({
    required this.aura,
    required this.status,
    required this.error,
    required this.nothingHeard,
    required this.onStart,
    required this.onStop,
  });

  @override
  Widget build(BuildContext context) {
    final listening = status == ReciteStatus.listening;
    final busy = status == ReciteStatus.loading || status == ReciteStatus.finishing;
    final trouble = status == ReciteStatus.failed || nothingHeard;
    final note = switch (status) {
      ReciteStatus.loading => 'Getting the checker ready',
      ReciteStatus.listening => 'Listening. Tap when you finish.',
      ReciteStatus.finishing => 'Checking',
      ReciteStatus.failed => error ?? 'The recitation checker could not start.',
      _ => nothingHeard ? 'Nothing heard. Check the microphone and try again.' : 'Tap, then recite',
    };
    const size = 158.0;

    return AuraCard(
      aura: aura,
      core: const AuraSpot(y: 24 + size / 2, size: Size.square(104)),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Semantics(
              button: !busy,
              label: listening ? 'Finish reciting' : 'Start reciting',
              child: GestureDetector(
                onTap: busy ? null : (listening ? onStop : onStart),
                child: Dial(
                  value: listening ? 1 : 0,
                  size: size,
                  color: listening ? Aura.needle : Colors.white,
                  child: busy
                      ? const SizedBox.square(
                          dimension: 34,
                          child: CircularProgressIndicator(color: Aura.ink, strokeWidth: 3),
                        )
                      : Icon(listening ? Qalam.stop : Qalam.mic, color: Aura.ink, size: 38),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (trouble) ...[
                const Icon(Qalam.warn, size: 19, color: Aura.ink),
                const SizedBox(width: 7),
              ],
              Flexible(
                child: Text(
                  note,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: trouble ? FontWeight.w600 : FontWeight.w500,
                    color: Aura.ink,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One capsule for each step of the lesson, lit as they are passed.
class _Progress extends StatelessWidget {
  final AppColors colors;
  final Aura aura;
  final int done;
  final int total;

  const _Progress({required this.colors, required this.aura, required this.done, required this.total});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$done of $total steps done',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
        child: Row(
          children: [
            for (var i = 0; i < total; i++)
              Expanded(
                child: Container(
                  height: 12,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    color: colors.foreground.withValues(alpha: 0.12),
                  ),
                  // Light runs into each as it is passed.
                  child: AnimatedFractionallySizedBox(
                    duration: const Duration(milliseconds: 620),
                    curve: Curves.easeOutCubic,
                    widthFactor: i < done ? 1 : 0,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        gradient: LinearGradient(colors: [aura.mid, Color.lerp(aura.mid, aura.glow, 0.7)!]),
                        boxShadow: [BoxShadow(color: aura.mid.withValues(alpha: 0.5), blurRadius: 8)],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

final _rightToLeft = RegExp(r'[\u0590-\u08FF]');

/// Meanings may be in Urdu, Persian or Pashto, as well as the ayah in Arabic.
TextDirection _directionOf(String text) => _rightToLeft.hasMatch(text) ? TextDirection.rtl : TextDirection.ltr;

class _OptionTile extends StatelessWidget {
  final AppColors colors;
  final Aura aura;
  final String text;
  final bool arabic;
  final bool selected;

  /// Null before the answer is checked.
  final bool? correct;
  final VoidCallback? onTap;

  const _OptionTile({
    required this.colors,
    required this.aura,
    required this.text,
    required this.arabic,
    required this.selected,
    required this.correct,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final showsAnswer = correct == true;
    final showsMistake = correct == false && selected;
    final lit = showsAnswer
        ? Aura.sage
        : showsMistake
            ? Aura.clay
            : (selected ? aura : null);
    final ink = lit == null ? colors.foreground : Aura.ink;

    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Semantics(
        button: true,
        selected: selected,
        child: GlassChoice(
          colors: colors,
          lit: lit,
          onTap: onTap,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          child: Row(
            textDirection: _directionOf(text),
            children: [
              Expanded(
                child: Text(
                  text,
                  textDirection: _directionOf(text),
                  style: arabic
                      ? _arabicStyle.copyWith(fontSize: 24, color: ink)
                      : TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: ink),
                ),
              ),
              if (showsAnswer || showsMistake)
                Icon(showsAnswer ? Qalam.checkCircle : Qalam.cancel, size: 22, color: Aura.ink),
            ],
          ),
        ),
      ),
    );
  }
}

class _WordChip extends StatelessWidget {
  final AppColors colors;
  final String word;

  /// Its colour once it has been put in the ayah.
  final Aura? picked;
  final VoidCallback? onTap;

  const _WordChip({required this.colors, required this.word, this.picked, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GlassChoice(
      colors: colors,
      lit: picked,
      radius: 22,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 8),
      child: Text(
        word,
        style: _arabicStyle.copyWith(fontSize: 22, color: picked == null ? colors.foreground : Aura.ink),
      ),
    );
  }
}

class _Blank extends StatelessWidget {
  final String? filled;

  const _Blank({required this.filled});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 72),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: filled == null ? 0.12 : 0.26),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xB3FFFFFF)),
      ),
      child: Text(
        filled ?? '؟',
        textAlign: TextAlign.center,
        style: _arabicStyle.copyWith(fontSize: 30, color: Colors.white),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  final AppColors colors;
  final bool checked;
  final bool wasRight;
  final bool canCheck;
  final bool isLast;
  final String rightText;
  final String wrongText;
  final String? detail;
  final VoidCallback onCheck;
  final VoidCallback onNext;

  const _Footer({
    required this.colors,
    required this.checked,
    required this.wasRight,
    required this.canCheck,
    required this.isLast,
    required this.rightText,
    required this.wrongText,
    required this.detail,
    required this.onCheck,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final light = wasRight ? Aura.sage : Aura.clay;
    return AnimatedSize(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      alignment: Alignment.bottomCenter,
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: checked ? 4 : 0),
        padding: checked
            ? const EdgeInsets.fromLTRB(10, 16, 10, 10)
            : const EdgeInsets.symmetric(horizontal: AppSpace.gutter, vertical: 10),
        foregroundDecoration: checked
            ? ShapeDecoration(
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(AppRadius.card + 4),
                  side: const BorderSide(color: Color(0xA6FFFFFF)),
                ),
              )
            : null,
        decoration: checked
            ? ShapeDecoration(
                shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(AppRadius.card + 4)),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [light.shift, light.edge, light.glow],
                ),
                shadows: [BoxShadow(color: light.mid.withValues(alpha: 0.45), blurRadius: 30)],
              )
            : const BoxDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (checked)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                child: Row(
                  children: [
                    Icon(
                      wasRight ? Qalam.checkCircle : Qalam.info,
                      color: Aura.ink,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(wasRight ? rightText : wrongText, style: AppText.title(Aura.ink, size: 17)),
                          if (detail != null) Text(detail!, style: const TextStyle(fontSize: 13, color: Aura.ink)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: checked ? onNext : (canCheck ? onCheck : null),
                // On its pastel ground the button stays dark in every theme.
                style:
                    checked ? FilledButton.styleFrom(backgroundColor: Aura.ink, foregroundColor: Colors.white) : null,
                child: Text(
                  checked ? (isLast ? 'Finish' : 'Continue') : 'Check',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Below a recitation, before it is checked: a way past it for someone who
/// can't speak aloud right now. A skip counts neither way.
class _SkipFooter extends StatelessWidget {
  final AppColors colors;
  final VoidCallback onSkip;

  const _SkipFooter({required this.colors, required this.onSkip});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 10, AppSpace.gutter, 10),
      child: SizedBox(
        height: 52,
        child: OutlinedButton(
          onPressed: onSkip,
          child: const Text("Can't recite now", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }
}

class _Result extends StatelessWidget {
  final AppColors colors;
  final double score;
  final int questionsRight;
  final int questions;
  final int wordsClean;
  final int wordsRecited;
  final int recitesSkipped;
  final bool heldBack;
  final VoidCallback onDone;

  /// The next of today's lessons, if any are left.
  final JourneyNode? next;
  final VoidCallback onNext;

  const _Result({
    required this.colors,
    required this.score,
    required this.heldBack,
    required this.questionsRight,
    required this.questions,
    required this.wordsClean,
    required this.wordsRecited,
    required this.recitesSkipped,
    required this.onDone,
    required this.next,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final (headline, note) = switch (score) {
      >= 0.8 => ('Well held', 'This lesson moves up a level and comes back later.'),
      _ when heldBack => ('Well read', 'To count it as memorised, recite it next time.'),
      >= 0.5 => ('Getting there', 'It stays at the same level and returns soon.'),
      _ => ('Go over it again', 'It will come back right away. Nothing is lost.'),
    };
    final lines = [
      if (questions > 0) '$questionsRight of $questions questions right',
      if (wordsRecited > 0) '$wordsClean of $wordsRecited words recited cleanly',
      if (recitesSkipped > 0) 'Reciting skipped this time',
    ];
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 8, AppSpace.gutter, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: Reveal.all([
            AuraCard(
              aura: score >= 0.8
                  ? Aura.sage
                  : score >= 0.5 || heldBack
                      ? Aura.orchid
                      : Aura.clay,
              core: const AuraSpot(y: 104, size: Size(220, 96)),
              padding: const EdgeInsets.fromLTRB(22, 60, 22, 24),
              child: Column(
                children: [
                  Burst(
                      on: score >= 0.8, child: DotNumber('${(score * 100).round()}%', color: Colors.white, height: 56)),
                  const SizedBox(height: 8),
                  FractionallySizedBox(
                    widthFactor: 0.68,
                    child: WaveLine(
                      value: score,
                      color: Colors.white,
                      waves: [Aura.needle, Colors.white.withValues(alpha: 0.5)],
                      height: 36,
                    ),
                  ),
                  const SizedBox(height: 52),
                  Text(headline, textAlign: TextAlign.center, style: AppText.display(Aura.ink, size: 32)),
                  const SizedBox(height: 10),
                  for (final line in lines)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        line,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: Aura.ink),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    note,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14.5, color: Aura.ink, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.pad),
            if (next != null) ...[
              FilledButton(onPressed: onNext, child: Text('Next: ${next!.title}')),
              const SizedBox(height: AppSpace.gap),
              OutlinedButton(onPressed: onDone, child: const Text('Stop here')),
            ] else
              FilledButton(onPressed: onDone, child: const Text('Finish')),
          ]),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final AppColors colors;
  final String title;
  final String body;

  const _Message({required this.colors, required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(title, style: AppText.display(colors.foreground, size: 28)),
          const SizedBox(height: 12),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: colors.muted, height: 1.4),
          ),
        ],
      ),
    );
  }
}

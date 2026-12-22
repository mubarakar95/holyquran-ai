import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/journey/curriculum.dart';
import '../../core/journey/exercises.dart';
import '../../core/journey/recitation_score.dart';
import '../../core/models/recitation.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/journey_provider.dart';
import '../../providers/recite_provider.dart';
import '../../providers/tajweed_provider.dart';
import '../tajweed/tajweed_hints_view.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';
import 'listen_view.dart';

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

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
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
                MaterialPageRoute<void>(builder: (_) => LessonScreen(node: _upNext!)),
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
        _Progress(colors: colors, value: (_index + (_checked ? 1 : 0)) / exercises.length),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 16, AppSpace.gutter, 16),
            children: [
              Text(exercise.instruction, style: AppText.display(colors.foreground, size: 24)),
              const SizedBox(height: 20),
              switch (exercise) {
                ChooseWordExercise e => _chooseWord(colors, e),
                MatchMeaningExercise e => _matchMeaning(colors, e),
                OrderWordsExercise e => _orderWords(colors, e),
                ReciteExercise e => _reciteBody(colors, e),
                ListenExercise e => ListenView(colors: colors, ayahs: e.ayahs),
              },
            ],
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
        AppCard(
          colors: colors,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 6,
              children: [
                for (var i = 0; i < e.words.length; i++)
                  if (i == e.blankIndex)
                    _Blank(colors: colors, filled: _checked ? e.words[i] : null)
                  else
                    Text(e.words[i], style: _arabicStyle.copyWith(color: colors.foreground)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        for (var i = 0; i < e.options.length; i++)
          _OptionTile(
            colors: colors,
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
        AppCard(
          colors: colors,
          child: Center(
            child: Text(
              e.arabic,
              textDirection: TextDirection.rtl,
              style: _arabicStyle.copyWith(fontSize: 34, color: colors.foreground),
            ),
          ),
        ),
        const SizedBox(height: 20),
        for (var i = 0; i < e.options.length; i++)
          _OptionTile(
            colors: colors,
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
                  outlined: true,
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
            colors: colors,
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
  final AppColors colors;
  final ReciteStatus status;
  final String? error;
  final bool nothingHeard;
  final VoidCallback onStart;
  final VoidCallback onStop;

  const _MicControl({
    required this.colors,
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
    final note = switch (status) {
      ReciteStatus.loading => 'Getting the checker ready',
      ReciteStatus.listening => 'Listening. Tap when you finish.',
      ReciteStatus.finishing => 'Checking',
      ReciteStatus.failed => error ?? 'The recitation checker could not start.',
      _ => nothingHeard ? 'Nothing heard. Check the microphone and try again.' : 'Tap, then recite',
    };

    return Column(
      children: [
        SizedBox(
          width: 84,
          height: 84,
          child: busy
              ? Padding(
                  padding: const EdgeInsets.all(22),
                  child: CircularProgressIndicator(color: colors.accent, strokeWidth: 3),
                )
              : Semantics(
                  button: true,
                  label: listening ? 'Finish reciting' : 'Start reciting',
                  child: Material(
                    color: listening ? colors.pill : colors.accent,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: listening ? onStop : onStart,
                      child: Icon(
                        listening ? Icons.stop_rounded : Icons.mic_rounded,
                        color: colors.onPill,
                        size: 38,
                      ),
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 14),
        Text(
          note,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            color: status == ReciteStatus.failed || nothingHeard ? Colors.redAccent : colors.muted,
          ),
        ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  final AppColors colors;
  final double value;

  const _Progress({required this.colors, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => LinearProgressIndicator(
            value: v,
            minHeight: 8,
            backgroundColor: colors.border,
            valueColor: AlwaysStoppedAnimation(colors.accent),
          ),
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
  final String text;
  final bool arabic;
  final bool selected;

  /// Null before the answer is checked.
  final bool? correct;
  final VoidCallback? onTap;

  const _OptionTile({
    required this.colors,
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
    final border = showsAnswer
        ? colors.accent
        : showsMistake
            ? Colors.redAccent
            : selected
                ? colors.accent
                : colors.border;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              color: selected && correct == null
                  ? Color.alphaBlend(colors.accent.withValues(alpha: 0.1), colors.surface)
                  : colors.surface,
              borderRadius: BorderRadius.circular(AppRadius.button),
              border: Border.all(color: border, width: 1.6),
              // Raised on its edge, like the buttons.
              boxShadow: [BoxShadow(color: border, offset: const Offset(0, 3))],
            ),
            child: Text(
              text,
              textDirection: _directionOf(text),
              style: arabic
                  ? _arabicStyle.copyWith(fontSize: 24, color: colors.foreground)
                  : TextStyle(fontSize: 17, color: colors.foreground),
            ),
          ),
        ),
      ),
    );
  }
}

class _WordChip extends StatelessWidget {
  final AppColors colors;
  final String word;
  final bool outlined;
  final VoidCallback? onTap;

  const _WordChip({
    required this.colors,
    required this.word,
    this.outlined = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: outlined ? colors.surface : colors.accent.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(AppRadius.tile),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.tile),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: outlined ? colors.border : colors.accent),
          ),
          child: Text(word, style: _arabicStyle.copyWith(fontSize: 22, color: colors.foreground)),
        ),
      ),
    );
  }
}

class _Blank extends StatelessWidget {
  final AppColors colors;
  final String? filled;

  const _Blank({required this.colors, required this.filled});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 72),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: filled == null ? 0.10 : 0.18),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.accent),
      ),
      child: Text(
        filled ?? '؟',
        textAlign: TextAlign.center,
        style: _arabicStyle.copyWith(color: colors.foreground),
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
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 10, AppSpace.gutter, 10),
      decoration: BoxDecoration(
        color: checked
            ? (wasRight ? colors.accent.withValues(alpha: 0.10) : Colors.redAccent.withValues(alpha: 0.08))
            : Colors.transparent,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (checked)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Icon(
                    wasRight ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                    color: wasRight ? colors.accent : Colors.redAccent,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(wasRight ? rightText : wrongText, style: AppText.title(colors.foreground, size: 17)),
                        if (detail != null) Text(detail!, style: TextStyle(fontSize: 13, color: colors.muted)),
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
              child: Text(
                checked ? (isLast ? 'Finish' : 'Continue') : 'Check',
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ),
        ],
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
      decoration: BoxDecoration(border: Border(top: BorderSide(color: colors.border))),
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
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(headline, style: AppText.display(colors.foreground, size: 33)),
          const SizedBox(height: 12),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(line, style: TextStyle(fontSize: 17, color: colors.muted)),
            ),
          const SizedBox(height: 8),
          Text(note, style: TextStyle(fontSize: 15, color: colors.muted, height: 1.4)),
          const SizedBox(height: 32),
          if (next != null) ...[
            FilledButton(onPressed: onNext, child: Text('Next: ${next!.title}')),
            const SizedBox(height: AppSpace.gap),
            OutlinedButton(onPressed: onDone, child: const Text('Stop here')),
          ] else
            FilledButton(onPressed: onDone, child: const Text('Finish')),
        ],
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

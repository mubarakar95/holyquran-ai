import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/journey/curriculum.dart';
import '../../core/journey/exercises.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/journey_provider.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';

const _arabicStyle = TextStyle(fontFamily: 'Amiri', fontSize: 26, height: 1.9);

/// Runs one short lesson: a handful of exercises, then the result.
class LessonScreen extends ConsumerStatefulWidget {
  final JourneyNode node;

  const LessonScreen({super.key, required this.node});

  @override
  ConsumerState<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends ConsumerState<LessonScreen> {
  List<Exercise>? _exercises;
  int _index = 0;
  int _right = 0;
  bool _checked = false;
  bool _wasRight = false;
  bool _finished = false;

  // Answer being built for the current exercise.
  int? _picked;
  final List<String> _ordered = [];

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
    final words = ref.watch(nodeWordsProvider(widget.node.id));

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
          _exercises ??= buildLesson(
            ayahs: data.ayahs,
            pool: data.pool,
            // Seeded by node, so going back to a lesson is not a memory test
            // of the previous shuffle.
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
              right: _right,
              total: exercises.length,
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
    return Column(
      children: [
        _Progress(colors: colors, value: (_index + (_checked ? 1 : 0)) / exercises.length),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 20),
            children: [
              Text(exercise.instruction, style: AppText.display(colors.foreground, size: 24)),
              const SizedBox(height: 20),
              switch (exercise) {
                ChooseWordExercise e => _chooseWord(colors, e),
                MatchMeaningExercise e => _matchMeaning(colors, e),
                OrderWordsExercise e => _orderWords(colors, e),
              },
            ],
          ),
        ),
        _Footer(
          colors: colors,
          checked: _checked,
          wasRight: _wasRight,
          canCheck: _canCheck(exercise),
          isLast: _index == exercises.length - 1,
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

  // ── Answering ────────────────────────────────────────────────────────────

  bool _canCheck(Exercise exercise) => switch (exercise) {
        ChooseWordExercise() || MatchMeaningExercise() => _picked != null,
        OrderWordsExercise e => _ordered.length == e.correct.length,
      };

  void _check(Exercise exercise) {
    final right = switch (exercise) {
      ChooseWordExercise e => _picked == e.answerIndex,
      MatchMeaningExercise e => _picked == e.answerIndex,
      OrderWordsExercise e => _ordered.join(' ') == e.correct.join(' '),
    };
    setState(() {
      _checked = true;
      _wasRight = right;
      if (right) _right++;
    });
  }

  void _next(int total) {
    if (_index == total - 1) {
      ref.read(journeyProvider.notifier).recordLesson(widget.node.id, _right / total);
      setState(() => _finished = true);
      return;
    }
    setState(() {
      _index++;
      _checked = false;
      _wasRight = false;
      _picked = null;
      _ordered.clear();
    });
  }
}

// ── Pieces ─────────────────────────────────────────────────────────────────

class _Progress extends StatelessWidget {
  final AppColors colors;
  final double value;

  const _Progress({required this.colors, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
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
      child: Material(
        color: selected && correct == null
            ? colors.accent.withValues(alpha: 0.08)
            : colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.tile),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.tile),
              border: Border.all(color: border, width: selected || correct != null ? 2 : 1),
            ),
            child: Text(
              text,
              textAlign: arabic ? TextAlign.right : TextAlign.left,
              textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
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
  final VoidCallback onCheck;
  final VoidCallback onNext;

  const _Footer({
    required this.colors,
    required this.checked,
    required this.wasRight,
    required this.canCheck,
    required this.isLast,
    required this.onCheck,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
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
                  Text(
                    wasRight ? 'Right' : 'Not quite',
                    style: AppText.title(colors.foreground, size: 17),
                  ),
                ],
              ),
            ),
          SizedBox(
            height: 52,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.pill,
                foregroundColor: colors.onPill,
                disabledBackgroundColor: colors.border,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              onPressed: checked ? onNext : (canCheck ? onCheck : null),
              child: Text(
                checked ? (isLast ? 'Finish' : 'Continue') : 'Check',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Result extends StatelessWidget {
  final AppColors colors;
  final int right;
  final int total;
  final VoidCallback onDone;

  const _Result({
    required this.colors,
    required this.right,
    required this.total,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final share = total == 0 ? 0.0 : right / total;
    final (headline, note) = switch (share) {
      >= 0.8 => ('Well held', 'This lesson moves up a level and comes back later.'),
      >= 0.5 => ('Getting there', 'It stays at the same level and returns soon.'),
      _ => ('Go over it again', 'It will come back right away. Nothing is lost.'),
    };
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(headline, style: AppText.display(colors.foreground, size: 38)),
          const SizedBox(height: 12),
          Text('$right of $total right', style: TextStyle(fontSize: 17, color: colors.muted)),
          const SizedBox(height: 8),
          Text(note, style: TextStyle(fontSize: 15, color: colors.muted, height: 1.4)),
          const SizedBox(height: 32),
          SizedBox(
            height: 52,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.pill,
                foregroundColor: colors.onPill,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              onPressed: onDone,
              child: const Text('Back to the path',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          ),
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
      padding: const EdgeInsets.all(28),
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/vocabulary_models.dart';
import '../../core/theme/app_theme.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../../providers/service_providers.dart';
import '../../providers/settings_provider.dart';
import '../../providers/vocabulary_provider.dart';
import '../common/qalam.dart';
import '../common/motion.dart';

class QuizQuestion {
  final VocabularyWord word;
  final List<String> options;
  final int correctIndex;

  const QuizQuestion({
    required this.word,
    required this.options,
    required this.correctIndex,
  });
}

class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({super.key});

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  List<QuizQuestion> _questions = [];
  int _currentIndex = 0;
  int? _selectedOption;
  int _score = 0;
  bool _isLoading = true;
  bool _offline = false;

  @override
  void initState() {
    super.initState();
    _generateQuestions();
  }

  Future<void> _generateQuestions() async {
    final vocabState = ref.read(vocabularyProvider);
    final words = List<VocabularyWord>.from(vocabState.filteredWords);
    if (words.length < 4) {
      setState(() => _isLoading = false);
      return;
    }

    words.shuffle();
    var asked = const <VocabularyWord>[];
    try {
      // A few more than are asked about, to draw wrong answers from.
      asked = await ref
          .read(meaningsServiceProvider)
          .translateVocabulary(words.take(24).toList(), ref.read(settingsProvider).language);
    } catch (_) {
      _offline = true;
    }
    if (!mounted) return;

    final questions = <QuizQuestion>[];
    for (final word in asked.take(15)) {
      final others = {
        for (final w in asked)
          if (w.meaning != word.meaning) w.meaning
      }.toList()
        ..shuffle();
      if (others.length < 3) continue;
      final options = [word.meaning, ...others.take(3)]..shuffle();

      questions.add(QuizQuestion(
        word: word,
        options: options,
        correctIndex: options.indexOf(word.meaning),
      ));
    }

    setState(() {
      _questions = questions;
      _isLoading = false;
    });
  }

  void _handleSelectOption(int index) {
    if (_selectedOption != null) return;

    setState(() {
      _selectedOption = index;
    });

    final currentQ = _questions[_currentIndex];
    final isCorrect = index == currentQ.correctIndex;

    if (isCorrect) {
      _score++;
      ref.read(vocabularyProvider.notifier).markMastered(currentQ.word.arabic);
    } else {
      ref.read(vocabularyProvider.notifier).recordAnswer(currentQ.word.arabic, false);
    }

    Future.delayed(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      if (_currentIndex + 1 < _questions.length) {
        setState(() {
          _currentIndex++;
          _selectedOption = null;
        });
      } else {
        setState(() {
          _currentIndex++;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final colors = AppColors.fromMode(settings.theme);

    if (_isLoading) {
      return WashScaffold(
        aura: Aura.sky,
        colors: colors,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_questions.isEmpty) {
      return WashScaffold(
        aura: Aura.sky,
        colors: colors,
        appBar: AppBar(
          title: const Text('Vocabulary quiz'),
        ),
        body: Center(
          child: Text(
            _offline ? 'Connect once to fetch these meanings.' : 'Need at least 4 words in this scope to start a quiz',
            style: TextStyle(color: colors.muted),
          ),
        ),
      );
    }

    final isFinished = _currentIndex >= _questions.length;

    return WashScaffold(
      aura: Aura.sky,
      colors: colors,
      appBar: AppBar(
        title: const Text('Vocabulary quiz'),
      ),
      body: SafeArea(
        child: isFinished
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Burst(
                          on: _score * 5 >= _questions.length * 4,
                          child: AuraOrb(
                              aura: Aura.sage,
                              size: 110,
                              child: const Icon(Qalam.check, size: 44, color: Colors.white))),
                      const SizedBox(height: 16),
                      Text(
                        'Quiz done',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: colors.foreground,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Score: $_score / ${_questions.length}',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: colors.foreground,
                        ),
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Back to vocabulary'),
                      ),
                    ],
                  ),
                ),
              )
            : Padding(
                padding: const EdgeInsets.all(AppSpace.gutter),
                child: RevealGroup(
                  key: ValueKey(_currentIndex),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: Reveal.all([
                      // Header progress
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Question ${_currentIndex + 1} of ${_questions.length}',
                            style: TextStyle(fontSize: 13, color: colors.muted, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'Score: $_score',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: colors.foreground),
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      // Arabic Word Display
                      AuraCard(
                        aura: Aura.sky,
                        core: const AuraInset(50),
                        padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 46),
                        child: Center(
                          child: Text(
                            _questions[_currentIndex].word.arabic,
                            textAlign: TextAlign.center,
                            textDirection: TextDirection.rtl,
                            style: const TextStyle(fontFamily: 'Amiri', fontSize: 44, height: 1.6, color: Colors.white),
                          ),
                        ),
                      ),

                      const SizedBox(height: 28),

                      // 4 Options
                      ...List.generate(_questions[_currentIndex].options.length, (optIdx) {
                        final optionText = _questions[_currentIndex].options[optIdx];
                        final isSelected = _selectedOption == optIdx;
                        final isCorrect = optIdx == _questions[_currentIndex].correctIndex;

                        final lit = _selectedOption == null
                            ? null
                            : isCorrect
                                ? Aura.sage
                                : (isSelected ? Aura.clay : null);
                        final textColor = lit == null ? colors.foreground : Aura.ink;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: GlassChoice(
                            colors: colors,
                            lit: lit,
                            onTap: () => _handleSelectOption(optIdx),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            child: Row(
                              children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: textColor.withValues(alpha: 0.35)),
                                  ),
                                  child: Center(
                                    child: Text(
                                      String.fromCharCode(65 + optIdx),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    optionText,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ]),
                  ),
                ),
              ),
      ),
    );
  }
}

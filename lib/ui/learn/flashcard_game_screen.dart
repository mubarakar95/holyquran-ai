import 'dart:math';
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

class FlashcardGameScreen extends ConsumerStatefulWidget {
  const FlashcardGameScreen({super.key});

  @override
  ConsumerState<FlashcardGameScreen> createState() => _FlashcardGameScreenState();
}

class _FlashcardGameScreenState extends ConsumerState<FlashcardGameScreen> with SingleTickerProviderStateMixin {
  List<VocabularyWord> _queue = const [];
  bool _loading = true;
  int _currentIndex = 0;
  bool _isFlipped = false;
  late AnimationController _flipController;
  late Animation<double> _flipAnimation;

  int _knownCount = 0;
  int _learningCount = 0;

  @override
  void initState() {
    super.initState();
    final vocabState = ref.read(vocabularyProvider);
    _open(([...vocabState.filteredWords]..shuffle()).take(30).toList());

    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _flipAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _flipController, curve: Curves.easeInOut),
    );
  }

  Future<void> _open(List<VocabularyWord> words) async {
    var cards = const <VocabularyWord>[];
    try {
      cards = await ref.read(meaningsServiceProvider).translateVocabulary(words, ref.read(settingsProvider).language);
    } catch (_) {
      // Offline, with these surahs not yet kept: said on screen.
    }
    if (!mounted) return;
    setState(() {
      _queue = cards;
      _loading = false;
    });
  }

  void _flipCard() {
    if (_isFlipped) {
      _flipController.reverse();
    } else {
      _flipController.forward();
    }
    setState(() => _isFlipped = !_isFlipped);
  }

  void _handleAnswer(bool isKnown) {
    if (_currentIndex >= _queue.length) return;
    final currentWord = _queue[_currentIndex];

    ref.read(vocabularyProvider.notifier).recordAnswer(currentWord.arabic, isKnown);

    if (isKnown) {
      _knownCount++;
    } else {
      _learningCount++;
    }

    if (_currentIndex + 1 < _queue.length) {
      if (_isFlipped) {
        _flipController.reverse();
        _isFlipped = false;
      }
      setState(() {
        _currentIndex++;
      });
    } else {
      setState(() {
        _currentIndex++;
      });
    }
  }

  @override
  void dispose() {
    _flipController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final colors = AppColors.fromMode(settings.theme);

    if (_queue.isEmpty) {
      return WashScaffold(
        aura: Aura.sky,
        colors: colors,
        appBar: AppBar(title: const Text('Flashcards')),
        body: Center(
          child: _loading
              ? const CircularProgressIndicator()
              : Text('Connect once to fetch these meanings.', style: TextStyle(color: colors.muted)),
        ),
      );
    }

    final isFinished = _currentIndex >= _queue.length;

    return WashScaffold(
      aura: Aura.sky,
      colors: colors,
      appBar: AppBar(
        title: const Text('Flashcards'),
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
                          child: AuraOrb(
                              aura: Aura.sage,
                              size: 110,
                              child: const Icon(Qalam.check, size: 44, color: Colors.white))),
                      const SizedBox(height: 16),
                      Text(
                        'Session done',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: colors.foreground,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '$_knownCount known, $_learningCount still learning',
                        style: TextStyle(fontSize: 14, color: colors.muted),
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
            : Column(
                children: [
                  // Progress indicator
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Word ${_currentIndex + 1} of ${_queue.length}',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: colors.muted),
                        ),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              decoration: BoxDecoration(
                                color: Aura.sage.edge,
                                borderRadius: BorderRadius.circular(AppRadius.pill),
                              ),
                              child: Text(
                                '✓ $_knownCount',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Aura.ink),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              decoration: BoxDecoration(
                                color: Aura.clay.edge,
                                borderRadius: BorderRadius.circular(AppRadius.pill),
                              ),
                              child: Text(
                                '↺ $_learningCount',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Aura.ink),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Flippable Flashcard
                  Expanded(
                    child: Center(
                      child: Reveal(
                          key: ValueKey(_currentIndex),
                          child: GestureDetector(
                            onTap: _flipCard,
                            child: AnimatedBuilder(
                              animation: _flipAnimation,
                              builder: (context, child) {
                                final angle = _flipAnimation.value * pi;
                                final isUnder = angle > pi / 2;

                                return Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.identity()
                                    ..setEntry(3, 2, 0.001)
                                    ..rotateY(angle),
                                  child: SizedBox(
                                    width: min(360, MediaQuery.of(context).size.width - AppSpace.gutter * 2),
                                    height: 360,
                                    child: AuraCard(
                                      aura: isUnder ? Aura.sage : Aura.sky,
                                      core: const AuraInset(74),
                                      padding: const EdgeInsets.all(56),
                                      child: Center(
                                        child: isUnder
                                            ? Transform(
                                                alignment: Alignment.center,
                                                transform: Matrix4.identity()..rotateY(pi),
                                                child: Column(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      _queue[_currentIndex].meaning,
                                                      textAlign: TextAlign.center,
                                                      style: TextStyle(
                                                        fontSize: 22,
                                                        fontWeight: FontWeight.bold,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 12),
                                                    Text(
                                                      'Tap to flip back',
                                                      style: TextStyle(fontSize: 13, color: const Color(0xD9FFFFFF)),
                                                    ),
                                                  ],
                                                ),
                                              )
                                            : Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    _queue[_currentIndex].arabic,
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                      fontFamily: 'Amiri',
                                                      fontSize: 46,
                                                      fontWeight: FontWeight.bold,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 12),
                                                  Text(
                                                    'Tap to reveal meaning',
                                                    style: TextStyle(fontSize: 13, color: const Color(0xD9FFFFFF)),
                                                  ),
                                                ],
                                              ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          )),
                    ),
                  ),

                  // Actions
                  Padding(
                    padding: const EdgeInsets.all(AppSpace.gutter),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _handleAnswer(false),
                            child: const Text('Still learning'),
                          ),
                        ),
                        const SizedBox(width: AppSpace.gap),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => _handleAnswer(true),
                            child: const Text('I know it'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

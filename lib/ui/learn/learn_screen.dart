import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/vocabulary_models.dart';
import '../../core/models/qcf4_models.dart';
import '../../core/theme/app_theme.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../../providers/settings_provider.dart';
import '../../providers/vocabulary_provider.dart';
import 'flashcard_game_screen.dart';
import 'quiz_screen.dart';
import '../common/qalam.dart';
import '../common/motion.dart';

class LearnVocabularyScreen extends ConsumerWidget {
  const LearnVocabularyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vocabState = ref.watch(vocabularyProvider);
    final settings = ref.watch(settingsProvider);
    final colors = AppColors.fromMode(settings.theme);

    final vocabNotifier = ref.read(vocabularyProvider.notifier);

    if (vocabState.isLoading) {
      return WashScaffold(
        aura: Aura.sage,
        colors: colors,
        appBar: AppBar(
          title: const Text('Vocabulary'),
        ),
        body: const Center(
          child: CircularProgressIndicator(color: Aura.ink),
        ),
      );
    }

    return WashScaffold(
      aura: Aura.sage,
      colors: colors,
      appBar: AppBar(
        title: const Text('Vocabulary'),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(AppSpace.gutter, 4, AppSpace.gutter, MediaQuery.paddingOf(context).bottom + 16),
        children: Reveal.all([
          // Scope Selector Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.glass,
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Words from',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: colors.muted),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    // Scope Type Selector
                    Expanded(
                      flex: 2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: colors.glass,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<ScopeType>(
                            value: vocabState.scopeType,
                            dropdownColor: colors.surface,
                            isExpanded: true,
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: colors.foreground),
                            items: const [
                              DropdownMenuItem(value: ScopeType.surah, child: Text('Surah')),
                              DropdownMenuItem(value: ScopeType.juz, child: Text('Juz')),
                              DropdownMenuItem(value: ScopeType.page, child: Text('Page')),
                              DropdownMenuItem(value: ScopeType.all, child: Text('All Words')),
                            ],
                            onChanged: (newType) {
                              if (newType != null) {
                                vocabNotifier.setScope(newType, newType == ScopeType.all ? 0 : 1);
                              }
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Scope Value Selector
                    if (vocabState.scopeType != ScopeType.all)
                      Expanded(
                        flex: 3,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: colors.glass,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int>(
                              value: vocabState.scopeValue,
                              dropdownColor: colors.surface,
                              isExpanded: true,
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: colors.foreground),
                              items: vocabState.scopeType == ScopeType.surah
                                  ? List.generate(114, (idx) {
                                      final sNum = idx + 1;
                                      final sName = SURAH_NAMES[sNum]?.englishName ?? 'Surah $sNum';
                                      return DropdownMenuItem(
                                        value: sNum,
                                        child: Text('$sNum. $sName'),
                                      );
                                    })
                                  : vocabState.scopeType == ScopeType.juz
                                      ? List.generate(30, (idx) {
                                          final jNum = idx + 1;
                                          return DropdownMenuItem(
                                            value: jNum,
                                            child: Text('Juz $jNum'),
                                          );
                                        })
                                      : List.generate(604, (idx) {
                                          final pNum = idx + 1;
                                          return DropdownMenuItem(
                                            value: pNum,
                                            child: Text('Page $pNum'),
                                          );
                                        }),
                              onChanged: (newVal) {
                                if (newVal != null) {
                                  vocabNotifier.setScope(vocabState.scopeType, newVal);
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpace.gap),

          BentoRow(
            children: [
              _stat(Aura.sage, 'Mastered', vocabState.stats.mastered),
              _stat(Aura.sky, 'Learned', vocabState.stats.learned),
            ],
          ),
          BentoRow(
            children: [
              _stat(Aura.clay, 'Learning', vocabState.stats.learning),
              _stat(Aura.orchid, 'New', vocabState.stats.newWords),
            ],
          ),
          const SizedBox(height: 6),
          FilledButton.icon(
            onPressed: vocabState.filteredWords.isEmpty
                ? null
                : () => Navigator.push(context, OpenRoute(builder: (_) => const FlashcardGameScreen())),
            icon: const Icon(Qalam.cards, size: 20),
            label: const Text('Flashcards'),
          ),
          const SizedBox(height: AppSpace.gap),
          OutlinedButton.icon(
            onPressed: vocabState.filteredWords.length < 4
                ? null
                : () => Navigator.push(context, OpenRoute(builder: (_) => const QuizScreen())),
            icon: const Icon(Qalam.quiz, size: 20),
            label: const Text('Start quiz'),
          ),

          const SizedBox(height: 24),

          // Surah Mastery Overview Section
          Text(
            'By surah',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: colors.foreground),
          ),
          const SizedBox(height: 10),

          ...vocabState.surahMastery.map((m) {
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: colors.glass,
                borderRadius: BorderRadius.circular(AppRadius.card),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${m.number}. ${m.englishName}',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: colors.foreground),
                      ),
                      Text(
                        '${m.mastered}/${m.total} mastered',
                        style: TextStyle(fontSize: 11, color: colors.muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: m.percent,
                      minHeight: 6,
                      backgroundColor: colors.glass,
                      color: Aura.orchid.mid,
                    ),
                  ),
                ],
              ),
            );
          }),
        ]),
      ),
    );
  }

  Widget _stat(Aura aura, String title, int words) => AuraCard(
        aura: aura,
        core: const AuraCore(at: Alignment(0, 0.35), width: 0.6, height: 0.2),
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: Aura.ink)),
            const SizedBox(height: 22),
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: DotNumber(grouped(words), color: Colors.white, height: 30),
              ),
            ),
          ],
        ),
      );
}

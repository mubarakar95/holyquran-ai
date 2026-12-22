import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/ask_service.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_tab_provider.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/service_providers.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';
import '../common/gemini_key_dialog.dart';

final askServiceProvider = Provider<AskService>((ref) => AskService());

/// The cited ayahs in the reader's language, as they become available.
final _ayahMeaningProvider = FutureProvider.autoDispose.family<String?, String>((ref, verseKey) async {
  final language = ref.watch(settingsProvider.select((s) => s.language));
  final surah = int.parse(verseKey.split(':').first);
  return (await ref.watch(meaningsServiceProvider).translation(language, surah))[verseKey];
});

/// Ask what the Quran says. Answers cite ayahs, and each opens in the mushaf,
/// which is where the Arabic is shown.
class AskScreen extends ConsumerStatefulWidget {
  const AskScreen({super.key});

  @override
  ConsumerState<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends ConsumerState<AskScreen> {
  final _question = TextEditingController();
  StreamSubscription<AskEvent>? _running;
  AskAnswer? _answer;
  String? _status;
  String? _error;

  @override
  void dispose() {
    _running?.cancel();
    _question.dispose();
    super.dispose();
  }

  void _ask() {
    final question = _question.text.trim();
    if (question.length < 3 || _running != null) return;
    final key = ref.read(settingsProvider).geminiApiKey;
    FocusScope.of(context).unfocus();
    setState(() {
      _answer = null;
      _error = null;
      _status = 'Thinking…';
    });
    void finish() => setState(() {
          _running = null;
          _status = null;
        });
    _running = ref.read(askServiceProvider).ask(question, key, language: ref.read(settingsProvider).language.code).listen(
      (event) {
        setState(() {
          if (event is AskSearching) _status = 'Searching: ${event.query}';
          if (event is AskAnswer) {
            _answer = event;
            _status = null;
          }
        });
      },
      onError: (Object error) {
        _error = error is AskException ? error.message : 'Something went wrong.';
        finish();
      },
      onDone: finish,
      cancelOnError: true,
    );
  }

  Future<void> _openInMushaf(String verseKey) async {
    final pages = await ref.read(quranDataServiceProvider).loadVersePageMap();
    final page = pages[verseKey];
    if (page == null || !mounted) return;
    final mushaf = ref.read(quranPageProvider.notifier);
    ref.read(appTabProvider.notifier).state = AppTab.mushaf;
    mushaf.goToPage(page);
    mushaf.openAyahSheet(verseKey);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final colors = AppColors.fromMode(settings.theme);
    final hasKey = settings.geminiApiKey.isNotEmpty;

    final padding = MediaQuery.paddingOf(context);

    return Material(
      color: colors.background,
      child: ListView(
        // Bottom padding clears the floating tab bar.
        padding: EdgeInsets.fromLTRB(20, padding.top + 24, 20, padding.bottom + 24),
        children: [
          Text('Ask the Quran', style: AppText.display(colors.foreground, size: 34)),
          const SizedBox(height: 6),
          Text('Answers that cite their ayahs.', style: TextStyle(fontSize: 16, color: colors.muted)),
          const SizedBox(height: 22),
          if (!hasKey) ...[
            const Text('Add your own Gemini API key to ask questions.'),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => GeminiKeyDialog.show(context, ref, audioSync: false),
              child: const Text('Add Gemini key'),
            ),
          ] else ...[
            TextField(
              controller: _question,
              maxLength: 500,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _ask(),
              decoration: const InputDecoration(
                labelText: 'Your question',
              ),
            ),
            FilledButton(onPressed: _running == null ? _ask : null, child: const Text('Ask')),
            const SizedBox(height: 8),
            Text(
              'Your question and key go to the AI service and to Google Gemini.',
              style: TextStyle(fontSize: 11, color: colors.muted),
            ),
          ],
          const SizedBox(height: 16),
          if (_status != null) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            Text(_status!, style: TextStyle(color: colors.muted)),
          ],
          if (_error != null) Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          if (_answer != null) ..._result(_answer!, colors),
        ],
      ),
    );
  }

  List<Widget> _result(AskAnswer answer, AppColors colors) {
    if (answer.kind != 'answer') return [Text(answer.message)];
    return [
      for (final point in answer.points)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text('${point.text}  [${point.refs.join(', ')}]'),
        ),
      Text(answer.notice, style: TextStyle(fontSize: 12, color: colors.muted)),
      const SizedBox(height: 12),
      for (final ayah in answer.ayahs)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AppCard(
            colors: colors,
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: ListTile(
              title: Text('${ayah.surahName} ${ayah.key}', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(ref.watch(_ayahMeaningProvider(ayah.key)).valueOrNull ?? ayah.en),
              trailing: Icon(Icons.menu_book_rounded, color: colors.accent),
              onTap: () => _openInMushaf(ayah.key),
            ),
          ),
        ),
    ];
  }
}

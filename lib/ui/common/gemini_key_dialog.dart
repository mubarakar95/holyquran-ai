import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/settings_provider.dart';
import '../../providers/audio_player_provider.dart';
import 'aura.dart';
import 'qalam.dart';

class GeminiKeyDialog extends ConsumerStatefulWidget {
  final AppColors colors;

  /// False when only the key is wanted (Ask the Quran): the wording changes and
  /// saving does not turn on segmented audio.
  final bool audioSync;

  const GeminiKeyDialog({super.key, required this.colors, this.audioSync = true});

  static void show(BuildContext context, WidgetRef ref, {bool audioSync = true}) {
    final settings = ref.read(settingsProvider);
    final colors = AppColors.fromMode(settings.theme);
    showDialog(
      context: context,
      builder: (ctx) => GeminiKeyDialog(colors: colors, audioSync: audioSync),
    );
  }

  @override
  ConsumerState<GeminiKeyDialog> createState() => _GeminiKeyDialogState();
}

class _GeminiKeyDialogState extends ConsumerState<GeminiKeyDialog> {
  late final TextEditingController _controller;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(settingsProvider).geminiApiKey);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final ink = TextStyle(fontSize: 15, height: 1.42, color: colors.foreground);

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      backgroundColor: colors.isDark ? const Color(0xFF1B1922) : colors.surface,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(AppRadius.card)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const AuraOrb(
                    aura: Aura.sky,
                    size: 48,
                    child: QalamIcon(Qalam.key, size: 23, color: Colors.white, nuqta: Aura.needle),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Gemini key', style: AppText.title(colors.foreground)),
                        Text(
                          widget.audioSync ? 'Clause Synchronization' : 'Ask the Quran',
                          style: TextStyle(fontSize: 13.5, color: colors.foreground.withValues(alpha: 0.75)),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: QalamIcon(Qalam.close, size: 21, color: colors.foreground),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                widget.audioSync
                    ? 'To enable intelligent audio segmentation and clause-by-clause synchronization, connect your Google Gemini API key.'
                    : 'To ask questions, connect your own Google Gemini API key.',
                style: ink,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _controller,
                obscureText: _obscure,
                autocorrect: false,
                enableSuggestions: false,
                style: ink,
                decoration: InputDecoration(
                  hintText: 'Your API key',
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(_obscure ? Qalam.eye : Qalam.eyeOff, size: 20),
                        tooltip: _obscure ? 'Show the key' : 'Hide the key',
                        onPressed: () => setState(() => _obscure = !_obscure),
                        color: colors.foreground,
                      ),
                      IconButton(
                        icon: const Icon(Qalam.paste, size: 20),
                        tooltip: 'Paste from clipboard',
                        onPressed: () async {
                          final data = await Clipboard.getData(Clipboard.kTextPlain);
                          if (data?.text != null) {
                            _controller.text = data!.text!.trim();
                          }
                        },
                        color: colors.foreground,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: () {
                  Clipboard.setData(const ClipboardData(text: 'https://aistudio.google.com/app/apikey'));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Copied link: https://aistudio.google.com/app/apikey'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                style: TextButton.styleFrom(
                  foregroundColor: colors.foreground,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                icon: const Icon(Qalam.link, size: 18),
                label: const Text('Copy the link to get a free key'),
              ),
              const SizedBox(height: 12),
              AuraButton(
                aura: Aura.sky,
                label: 'Save & Connect',
                icon: Qalam.check,
                wide: true,
                onPressed: () {
                  final key = _controller.text.trim();
                  ref.read(settingsProvider.notifier).setGeminiApiKey(key);
                  if (key.isNotEmpty && widget.audioSync) {
                    // Also enable segmented mode if it was off
                    if (!ref.read(audioPlayerProvider).segmentedMode) {
                      ref.read(audioPlayerProvider.notifier).toggleSegmentedMode();
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Gemini API Key connected! AI Synchronization enabled.'),
                        duration: Duration(seconds: 3),
                      ),
                    );
                  }
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

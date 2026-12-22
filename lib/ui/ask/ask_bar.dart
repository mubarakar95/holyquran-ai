import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/ask_provider.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../common/motion.dart';
import '../common/qalam.dart';

/// Where a question is written. While one is being answered it can be stopped
/// here.
class AskBar extends StatelessWidget {
  static const longest = 500;

  final AppColors colors;
  final Aura aura;
  final TextEditingController question;
  final FocusNode focus;
  final bool running;
  final VoidCallback onAsk;
  final VoidCallback onStop;

  const AskBar({
    super.key,
    required this.colors,
    required this.aura,
    required this.question,
    required this.focus,
    required this.running,
    required this.onAsk,
    required this.onStop,
  });

  @override
  Widget build(BuildContext context) => GlassPanel(
        colors: colors,
        radius: 30,
        padding: const EdgeInsets.fromLTRB(20, 6, 6, 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: TextField(
                  controller: question,
                  focusNode: focus,
                  minLines: 1,
                  maxLines: 4,
                  readOnly: running,
                  textInputAction: TextInputAction.send,
                  textCapitalization: TextCapitalization.sentences,
                  inputFormatters: [LengthLimitingTextInputFormatter(longest)],
                  onTapOutside: (_) => focus.unfocus(),
                  onSubmitted: (_) => onAsk(),
                  cursorColor: aura.mid,
                  style: TextStyle(fontSize: 16.5, height: 1.35, color: colors.foreground),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    hintMaxLines: 1,
                    hintText: running ? 'Searching the Quran' : 'Ask a question',
                    hintStyle: TextStyle(fontSize: 16.5, color: colors.foreground.withValues(alpha: 0.6)),
                  ),
                ),
              ),
            ),
            ValueListenableBuilder(
              valueListenable: question,
              builder: (context, value, _) {
                final length = value.text.trim().length;
                final ready = running || length >= AskNotifier.shortest;
                final left = longest - value.text.length;
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (left <= 80)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          '$left',
                          semanticsLabel: '$left letters left',
                          style: TextStyle(fontSize: 13, color: colors.foreground.withValues(alpha: 0.75)),
                        ),
                      ),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: running ? 'Stop' : 'Ask',
                      child: Semantics(
                        container: true,
                        button: true,
                        enabled: ready,
                        label: running ? 'Stop' : 'Ask',
                        excludeSemantics: true,
                        onTap: ready ? (running ? onStop : onAsk) : null,
                        child: Springy(
                          radius: AppRadius.pill,
                          enabled: ready,
                          child: GestureDetector(
                            onTap: ready
                                ? () {
                                    HapticFeedback.lightImpact();
                                    running ? onStop() : onAsk();
                                  }
                                : null,
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 220),
                              opacity: ready ? 1 : 0.45,
                              child: AuraOrb(
                                aura: aura,
                                size: 46,
                                child: running
                                    ? const Icon(Qalam.stop, size: 21, color: Colors.white)
                                    // An arrow that sends upwards.
                                    : const RotatedBox(
                                        quarterTurns: 3,
                                        child: Icon(Qalam.arrowRight, size: 21, color: Colors.white),
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      );
}

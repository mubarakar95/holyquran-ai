import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/qcf4_models.dart';
import '../../core/models/recitation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tajweed/tajweed_hints.dart';
import '../../providers/recite_provider.dart';
import '../../providers/tajweed_provider.dart';
import '../common/app_ui.dart';
import '../tajweed/tajweed_hints_view.dart';

/// What the check can and cannot do, shown wherever results are.
const reciteLimits = 'Words are checked by one AI model and tajweed hints come from another. Both run on '
    'your phone and both can be wrong, so keep reciting to a teacher.';

String _surahName(int number) => SURAH_NAMES[number]?.englishName ?? 'Surah $number';

String _tajweedLine(RecitationState state, List<TajweedHint>? hints) => switch (state.tajweed) {
      TajweedStatus.off => 'Words checked',
      TajweedStatus.listening || TajweedStatus.checking => 'Checking tajweed…',
      TajweedStatus.failed => 'Tajweed check did not run',
      TajweedStatus.done => hints == null || hints.isEmpty
          ? 'No tajweed hints'
          : '${hints.length} tajweed ${hints.length == 1 ? 'hint' : 'hints'}',
    };

String _count(int mistakes) =>
    mistakes == 0 ? 'No mistakes found' : '$mistakes ${mistakes == 1 ? 'place' : 'places'} to check';

/// The controls under the page while a recitation is being checked.
class RecitePanel extends ConsumerWidget {
  final AppColors colors;
  final VoidCallback onAgain;
  final VoidCallback onReview;

  const RecitePanel({super.key, required this.colors, required this.onAgain, required this.onReview});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(readerRecitationProvider);
    final hints = state.source == ReciteSource.reader ? ref.watch(takeHintsProvider) : null;
    final controller = ref.read(reciteProvider.notifier);
    final from = state.from;

    final (title, detail) = switch (state.status) {
      ReciteStatus.loading => ('Getting ready…', 'Loading the checker on this phone'),
      ReciteStatus.listening => (
          state.current == null ? 'Recite now' : 'Listening',
          state.current == null ? 'From ${_surahName(from!.surah)}, ayah ${from.ayah}' : _count(state.mistakes.length),
        ),
      ReciteStatus.finishing => ('Checking…', 'Reading the last words'),
      ReciteStatus.done => (
          state.furthest == null ? 'Nothing heard' : _count(state.mistakes.length),
          state.furthest == null ? 'Check the microphone and try again' : _tajweedLine(state, hints),
        ),
      _ => ('Recitation check', state.error ?? ''),
    };

    final over = state.status == ReciteStatus.done || state.status == ReciteStatus.failed;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GlassPanel(
        colors: colors,
        radius: 30,
        padding: const EdgeInsets.fromLTRB(8, 8, 10, 8),
        child: Row(
          children: [
            if (over)
              IconButton(
                tooltip: 'Close',
                onPressed: controller.close,
                icon: Icon(Icons.close_rounded, color: colors.foreground),
              )
            else
              IconButton(
                tooltip: state.hideText ? 'Show the text' : 'Hide the text until recited',
                onPressed: controller.toggleHideText,
                icon: Icon(
                  state.hideText ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                  color: state.hideText ? colors.accent : colors.foreground,
                ),
              ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: colors.foreground)),
                  if (detail.isNotEmpty)
                    Text(detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: colors.muted)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (state.status == ReciteStatus.done) ...[
              if (state.mistakes.isNotEmpty || (hints?.isNotEmpty ?? false))
                TextButton(onPressed: onReview, child: const Text('Review')),
              _RoundButton(colors: colors, icon: Icons.mic_rounded, label: 'Recite again', onTap: onAgain),
            ] else if (state.status == ReciteStatus.failed)
              TextButton(onPressed: onAgain, child: const Text('Try again'))
            else if (state.status == ReciteStatus.finishing)
              const Padding(
                padding: EdgeInsets.all(14),
                child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else
              _RoundButton(
                colors: colors,
                icon: Icons.stop_rounded,
                label: 'Stop',
                glow: state.status == ReciteStatus.listening,
                onTap: controller.stop,
              ),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  final AppColors colors;
  final IconData icon;
  final String label;
  final bool glow;
  final VoidCallback onTap;

  const _RoundButton({
    required this.colors,
    required this.icon,
    required this.label,
    required this.onTap,
    this.glow = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.accent,
            boxShadow: [
              BoxShadow(
                color: colors.accent.withValues(alpha: glow ? 0.6 : 0.25),
                blurRadius: glow ? 22 : 8,
                spreadRadius: glow ? 2 : 0,
              ),
            ],
          ),
          child: Icon(icon, color: colors.isDark ? Colors.black : Colors.white, size: 28),
        ),
      ),
    );
  }
}

/// The places to look at again after a take.
Future<void> showReciteReview(
  BuildContext context,
  AppColors colors,
  List<Mistake> mistakes, {
  required ValueChanged<WordRef> onOpen,
}) {
  final sorted = [...mistakes]..sort((a, b) => a.at.compareTo(b.at));
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.7),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        children: [
          Text(_count(sorted.length), style: AppText.display(colors.foreground, size: 28)),
          const SizedBox(height: 6),
          Text(reciteLimits, style: TextStyle(fontSize: 13, color: colors.muted)),
          const SizedBox(height: 18),
          if (sorted.isNotEmpty)
            AppGroup(
              colors: colors,
              children: [
                for (final mistake in sorted)
                  AppRow(
                    colors: colors,
                    icon: Icons.error_outline_rounded,
                    title: mistake.label,
                    subtitle: '${_surahName(mistake.at.surah)} · ${mistake.where}',
                    onTap: () {
                      Navigator.of(sheet).pop();
                      onOpen(mistake.at);
                    },
                  ),
              ],
            ),
          const SizedBox(height: 16),
          TajweedHintsView(colors: colors, limit: 50),
        ],
      ),
    ),
  );
}

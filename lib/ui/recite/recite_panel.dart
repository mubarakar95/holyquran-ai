import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/qcf4_models.dart';
import '../../core/models/recitation.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tajweed/tajweed_hints.dart';
import '../../providers/recite_provider.dart';
import '../../providers/tajweed_provider.dart';
import '../audio/player_controls.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../common/light.dart';
import '../tajweed/tajweed_hints_view.dart';
import '../common/qalam.dart';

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

/// The reader's bar while a recitation is being checked.
class RecitePanel extends ConsumerWidget {
  final AppColors colors;
  final Aura aura;
  final VoidCallback onAgain;
  final VoidCallback onReview;

  const RecitePanel({
    super.key,
    required this.colors,
    required this.aura,
    required this.onAgain,
    required this.onReview,
  });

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

    final busy = state.status == ReciteStatus.loading || state.status == ReciteStatus.finishing;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 62),
      child: Row(
        children: [
          _Ear(
            aura: aura,
            busy: busy,
            heard: state.current,
            child: over
                ? OrbButton(aura: aura, icon: Qalam.mic, label: 'Recite again', size: 56, onTap: onAgain)
                : OrbButton(aura: aura, icon: Qalam.stop, label: 'Stop', size: 56, onTap: controller.stop),
          ),
          const SizedBox(width: 14),
          Expanded(child: BarWords(colors: colors, title: title, subtitle: detail, lines: 2)),
          const SizedBox(width: 6),
          if (state.status == ReciteStatus.done && (state.mistakes.isNotEmpty || (hints?.isNotEmpty ?? false)))
            TextButton(onPressed: onReview, child: const Text('Review')),
          if (over)
            IconButton(
              tooltip: 'Close',
              onPressed: controller.close,
              icon: QalamIcon(Qalam.close, size: 22, color: colors.foreground),
            )
          else
            IconButton(
              tooltip: state.hideText ? 'Show the text' : 'Hide the text until recited',
              onPressed: controller.toggleHideText,
              icon: QalamIcon(
                state.hideText ? Qalam.eyeOff : Qalam.eye,
                size: 24,
                color: colors.foreground,
                nuqta: state.hideText ? aura.mid : null,
              ),
            ),
        ],
      ),
    );
  }
}

/// A ring around the orb: it turns while the checker is busy, and gives a beat
/// for every word that is heard. It rests in between, as each beat draws the
/// mushaf page again.
class _Ear extends StatelessWidget {
  final Aura aura;
  final bool busy;
  final WordRef? heard;
  final Widget child;

  const _Ear({required this.aura, required this.busy, required this.heard, required this.child});

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: 62,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            if (busy)
              SizedBox.square(dimension: 62, child: CircularProgressIndicator(color: aura.mid, strokeWidth: 2.4))
            else if (heard != null && Ambient.moves(context))
              Positioned.fill(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(heard),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeOut,
                  builder: (context, t, _) => Transform.scale(
                    scale: 0.94 + 0.3 * t,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: aura.mid.withValues(alpha: 0.75 * (1 - t)), width: 2.5),
                      ),
                    ),
                  ),
                ),
              ),
            child,
          ],
        ),
      );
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
                    icon: Qalam.warn,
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

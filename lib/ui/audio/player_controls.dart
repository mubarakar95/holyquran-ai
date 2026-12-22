import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/quran_types.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/audio_player_provider.dart';
import '../common/aura.dart';
import '../common/light.dart';
import '../common/motion.dart';
import '../common/qalam.dart';

/// The lit ball that starts and stops things in a bar.
class OrbButton extends StatelessWidget {
  final Aura aura;
  final IconData icon;
  final String label;
  final double size;
  final VoidCallback onTap;

  const OrbButton({
    super.key,
    required this.aura,
    required this.icon,
    required this.label,
    required this.onTap,
    this.size = 52,
  });

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        label: label,
        onTap: onTap,
        excludeSemantics: true,
        child: Springy(
          radius: AppRadius.pill,
          child: GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              onTap();
            },
            child: AuraOrb(
              aura: aura,
              size: size,
              child: QalamIcon(icon, size: size * 0.46, color: Colors.white, nuqta: aura.glow),
            ),
          ),
        ),
      );
}

/// What a bar is about, over a line of detail.
class BarWords extends StatelessWidget {
  final AppColors colors;
  final String title;
  final String subtitle;
  final int lines;

  const BarWords({super.key, required this.colors, required this.title, required this.subtitle, this.lines = 1});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.title(colors.foreground, size: 15.5)),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 1),
            Text(
              subtitle,
              maxLines: lines,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: colors.foreground.withValues(alpha: 0.75)),
            ),
          ],
        ],
      );
}

/// The ayah being recited, a wave that runs its length, and the controls.
class PlayerControls extends ConsumerWidget {
  final AppColors colors;
  final Aura aura;
  final String title;

  /// What the last kind of repeat goes over: the surah, or the page.
  final String whole;
  final VoidCallback? onTitle;
  final VoidCallback onStop;

  /// See [WaveLine.still].
  final bool still;

  const PlayerControls({
    super.key,
    required this.colors,
    required this.aura,
    required this.title,
    required this.whole,
    required this.onStop,
    this.onTitle,
    this.still = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.read(audioPlayerProvider.notifier);
    final playing = ref.watch(audioPlayerProvider.select((s) => s.isPlaying));
    final loading = ref.watch(audioPlayerProvider.select((s) => s.isBuffering));
    final repeat = ref.watch(audioPlayerProvider.select((s) => s.repeatMode));
    final reciter = ref.watch(audioPlayerProvider.select((s) => s.reciter.name));
    double done(AudioPlayerState s) =>
        s.duration.inMilliseconds == 0 ? 0 : s.position.inMilliseconds / s.duration.inMilliseconds;
    // The line moves with its own waves. Where those stand still, step by step.
    final moves = !still && Ambient.moves(context);
    // Three steps a second at most: over the mushaf each one draws the page again.
    double stepped(AudioPlayerState s) {
      final steps = (s.duration.inMilliseconds / 330).clamp(1, 100).floor();
      return (done(s) * steps).round() / steps;
    }

    final step = moves ? 0.0 : ref.watch(audioPlayerProvider.select(stepped));
    Widget button(IconData icon, String tooltip, VoidCallback onPressed, {bool lit = false}) => IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: tooltip,
          onPressed: onPressed,
          icon: QalamIcon(icon, size: 21, color: colors.foreground, nuqta: lit ? aura.mid : colors.foreground),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(14, still ? 0 : 2, 14, still ? 2 : 4),
          child: WaveLine(
            value: step,
            live: moves ? () => player.mounted ? done(ref.read(audioPlayerProvider)) : 0 : null,
            still: still,
            color: colors.foreground,
            waves: [aura.mid, aura.glow, aura.edge],
            height: still ? 20 : 26,
          ),
        ),
        Row(
          children: [
            OrbButton(
              aura: aura,
              icon: playing ? Qalam.pause : Qalam.play,
              label: playing ? 'Pause' : 'Play',
              onTap: playing ? player.pause : player.resume,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTitle,
                child: BarWords(colors: colors, title: title, subtitle: loading ? 'Loading' : reciter),
              ),
            ),
            button(Qalam.previous, 'Previous ayah', player.prevAyah),
            button(Qalam.next, 'Next ayah', player.nextAyah),
            button(
              repeat == QuranRepeatMode.ayah ? Qalam.repeatOne : Qalam.repeat,
              switch (repeat) {
                QuranRepeatMode.none => 'Repeat is off',
                QuranRepeatMode.ayah => 'Repeating this ayah',
                QuranRepeatMode.page => 'Repeating $whole',
              },
              () => player.setRepeatMode(QuranRepeatMode.values[(repeat.index + 1) % 3]),
              lit: repeat != QuranRepeatMode.none,
            ),
            button(Qalam.close, 'Stop', onStop),
          ],
        ),
      ],
    );
  }
}

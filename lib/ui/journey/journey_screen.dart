import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/journey/curriculum.dart';
import '../../core/journey/review.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/journey_provider.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';
import 'lesson_screen.dart';

/// The learning path: stages of Juz Amma, one bubble per short lesson.
class JourneyScreen extends ConsumerWidget {
  const JourneyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
    final journey = ref.watch(journeyProvider);
    final now = DateTime.now();
    final states = journey.statesAt(now);
    final dueCount = journey.dueAt(now).length;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: colors.foreground,
        elevation: 0,
        title: Text('Journey', style: AppText.title(colors.foreground)),
      ),
      body: WashScreen(
        colors: colors,
        title: 'Juz Amma',
        subtitle: dueCount > 0
            ? '$dueCount ${dueCount == 1 ? 'lesson is' : 'lessons are'} ready to go over again.'
            : 'A few ayahs at a time, starting from the end.',
        children: [
          _Summary(colors: colors, journey: journey),
          const SizedBox(height: 28),
          for (final stage in journey.stages) ...[
            _StageHeader(colors: colors, stage: stage, states: states),
            const SizedBox(height: 12),
            for (var i = 0; i < stage.nodes.length; i++)
              _NodeBubble(
                colors: colors,
                node: stage.nodes[i],
                state: states[stage.nodes[i].id] ?? NodeState.locked,
                mastery: journey.mastery[stage.nodes[i].id],
                // Gently alternate so the column reads as a path.
                lean: switch (i % 4) { 0 => 0.0, 1 => 0.34, 2 => 0.0, _ => -0.34 },
              ),
            const SizedBox(height: 28),
          ],
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  final AppColors colors;
  final JourneyState journey;

  const _Summary({required this.colors, required this.journey});

  @override
  Widget build(BuildContext context) {
    final total = journey.allNodes.length;
    final started = journey.nodesStarted;
    return AppCard(
      colors: colors,
      child: Row(
        children: [
          _Stat(colors: colors, value: '$started', label: 'LESSONS DONE'),
          _Stat(colors: colors, value: '${journey.nodesMastered}', label: 'MASTERED'),
          _Stat(colors: colors, value: '$total', label: 'IN THE PATH'),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final AppColors colors;
  final String value;
  final String label;

  const _Stat({required this.colors, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: AppText.display(colors.foreground, size: 30)),
          const SizedBox(height: 4),
          Text(label, style: AppText.eyebrow(colors.muted)),
        ],
      ),
    );
  }
}

class _StageHeader extends StatelessWidget {
  final AppColors colors;
  final JourneyStage stage;
  final Map<String, NodeState> states;

  const _StageHeader({required this.colors, required this.stage, required this.states});

  @override
  Widget build(BuildContext context) {
    final done = stage.nodes
        .where((n) => (states[n.id] ?? NodeState.locked) != NodeState.locked)
        .where((n) => states[n.id] != NodeState.open)
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(stage.title, style: AppText.display(colors.foreground, size: 24)),
        const SizedBox(height: 4),
        Text(
          '${stage.subtitle}  ·  $done of ${stage.nodes.length}',
          style: TextStyle(fontSize: 14, color: colors.muted),
        ),
      ],
    );
  }
}

/// One lesson on the path.
class _NodeBubble extends ConsumerWidget {
  final AppColors colors;
  final JourneyNode node;
  final NodeState state;
  final Mastery? mastery;
  final double lean;

  const _NodeBubble({
    required this.colors,
    required this.node,
    required this.state,
    required this.mastery,
    required this.lean,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locked = state == NodeState.locked;
    final (fill, icon) = switch (state) {
      NodeState.locked => (colors.surface, Icons.lock_outline_rounded),
      NodeState.open => (colors.accent, Icons.play_arrow_rounded),
      NodeState.due => (colors.accent.withValues(alpha: 0.75), Icons.refresh_rounded),
      NodeState.resting => (colors.surface, Icons.check_rounded),
      NodeState.mastered => (colors.accent, Icons.star_rounded),
    };
    final onFill = switch (state) {
      NodeState.open || NodeState.due || NodeState.mastered => colors.onPill,
      _ => colors.muted,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Align(
        alignment: Alignment(lean, 0),
        child: Semantics(
          button: !locked,
          label: '${node.title}, ${_stateWord(state)}',
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            onTap: locked
                ? null
                : () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => LessonScreen(node: node)),
                    ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Column(
                children: [
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      color: fill,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: locked ? colors.border : Colors.transparent,
                        width: 1,
                      ),
                      boxShadow: locked || colors.isDark
                          ? null
                          : [
                              BoxShadow(
                                color: colors.accent.withValues(alpha: 0.22),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                    ),
                    child: Icon(icon, color: onFill, size: 28),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: 130,
                    child: Text(
                      node.title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: locked ? colors.muted : colors.foreground,
                      ),
                    ),
                  ),
                  if (mastery != null && mastery!.level > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: _Crowns(colors: colors, level: mastery!.level),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _stateWord(NodeState state) => switch (state) {
        NodeState.locked => 'locked',
        NodeState.open => 'ready to start',
        NodeState.due => 'ready to review',
        NodeState.resting => 'done',
        NodeState.mastered => 'mastered',
      };
}

class _Crowns extends StatelessWidget {
  final AppColors colors;
  final int level;

  const _Crowns({required this.colors, required this.level});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < Mastery.maxLevel; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1),
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < level ? colors.accent : colors.border,
              ),
            ),
          ),
      ],
    );
  }
}

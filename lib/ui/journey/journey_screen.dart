import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/journey/curriculum.dart';
import '../../core/journey/review.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/journey_provider.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../practice/plan_card.dart';
import '../practice/plan_screen.dart';
import 'lesson_screen.dart';
import '../common/qalam.dart';
import '../common/motion.dart';

const _nodeHeight = 116.0;
const _stageHeight = 66.0;

/// The learning path of the plan: its stages, one ball for each lesson.
class JourneyScreen extends ConsumerStatefulWidget {
  const JourneyScreen({super.key});

  @override
  ConsumerState<JourneyScreen> createState() => _JourneyScreenState();
}

class _JourneyScreenState extends ConsumerState<JourneyScreen> {
  late ScrollController _scroll = _openAtNext();

  /// Opens with the next lesson in view, however long the path is.
  ScrollController _openAtNext() {
    final journey = ref.read(journeyProvider);
    final states = journey.statesAt(DateTime.now());
    var offset = 0.0;
    for (final stage in journey.stages) {
      offset += _stageHeight;
      for (final node in stage.nodes) {
        if (states[node.id] == NodeState.open) {
          return ScrollController(initialScrollOffset: max(0, offset - 220));
        }
        offset += _nodeHeight;
      }
    }
    return ScrollController();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _editPlan() async {
    final before = ref.read(journeyProvider).stages;
    await Navigator.of(context).push(OpenRoute<void>(builder: (_) => const PlanScreen()));
    if (!mounted || identical(before, ref.read(journeyProvider).stages)) return;
    final old = _scroll;
    setState(() => _scroll = _openAtNext());
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
    final journey = ref.watch(journeyProvider);
    final states = journey.statesAt(DateTime.now());
    final rows = <Object>[
      for (final stage in journey.stages) ...[stage, ...stage.nodes],
    ];
    final places = {for (final (i, n) in journey.allNodes.indexed) n.id: i};

    return WashScaffold(
      aura: Aura.spark,
      colors: colors,
      appBar: AppBar(title: const Text('Learning path')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 4, AppSpace.gutter, AppSpace.gap),
            child: PlanCard(journey: journey, now: DateTime.now(), onTap: _editPlan),
          ),
          Expanded(
            child: ListView.builder(
              key: ObjectKey(journey.stages),
              controller: _scroll,
              padding:
                  EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, MediaQuery.paddingOf(context).bottom + 24),
              itemCount: rows.length,
              itemExtentBuilder: (i, _) => i >= rows.length
                  ? null
                  : rows[i] is JourneyStage
                      ? _stageHeight
                      : _nodeHeight,
              itemBuilder: (context, i) => switch (rows[i]) {
                JourneyStage stage => _StageHeader(colors: colors, stage: stage, states: states),
                JourneyNode node => Reveal(
                      child: _Ball(
                    colors: colors,
                    node: node,
                    state: states[node.id] ?? NodeState.locked,
                    mastery: journey.mastery[node.id],
                    // A slow curve, so the column reads as a path.
                    lean: 0.42 * sin(places[node.id]! * pi / 3),
                  )),
                _ => const SizedBox.shrink(),
              },
            ),
          ),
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
    final done = stage.nodes.where((n) => states[n.id] != NodeState.locked && states[n.id] != NodeState.open).length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  stage.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.title(colors.foreground, size: 17),
                ),
              ),
              Text('$done of ${stage.nodes.length}', style: AppText.eyebrow(colors.muted).copyWith(fontSize: 13)),
            ],
          ),
          const SizedBox(height: 1),
          Text(
            stage.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: colors.muted),
          ),
        ],
      ),
    );
  }
}

/// One lesson on the path: a ball, coloured as on the hifz home, that gives
/// when pressed.
class _Ball extends StatefulWidget {
  final AppColors colors;
  final JourneyNode node;
  final NodeState state;
  final Mastery? mastery;
  final double lean;

  const _Ball({
    required this.colors,
    required this.node,
    required this.state,
    required this.mastery,
    required this.lean,
  });

  @override
  State<_Ball> createState() => _BallState();
}

class _BallState extends State<_Ball> {
  static const _size = 60.0;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final state = widget.state;
    final locked = state == NodeState.locked;
    final open = state == NodeState.open;
    final (Aura aura, IconData icon) = switch (state) {
      NodeState.locked || NodeState.open => (Aura.orchid, Qalam.play),
      NodeState.due => (Aura.clay, Qalam.replay),
      NodeState.resting => (Aura.sage, Qalam.check),
      NodeState.mastered => (Aura.sky, Qalam.star),
    };
    final press = locked ? null : (bool down) => setState(() => _down = down);

    return Align(
      alignment: Alignment(widget.lean, 0),
      child: Semantics(
        button: !locked,
        label: '${widget.node.title}, ${_stateWord(state)}',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => press?.call(true),
          onTapCancel: () => press?.call(false),
          onTapUp: (_) => press?.call(false),
          onTap: locked
              ? null
              : () => Navigator.of(context).push(OpenRoute<void>(builder: (_) => LessonScreen(node: widget.node))),
          child: SizedBox(
            width: 170,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  duration: const Duration(milliseconds: 120),
                  scale: _down ? 0.9 : 1,
                  child: locked
                      ? Container(
                          width: _size,
                          height: _size,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: colors.muted.withValues(alpha: 0.4)),
                          ),
                          child: Icon(Qalam.lock, size: 20, color: colors.muted),
                        )
                      : _rippled(
                          open,
                          aura,
                          AuraOrb(
                            aura: aura,
                            size: _size,
                            child: QalamIcon(icon, size: 29, color: Colors.white, nuqta: Aura.needle),
                          ),
                        ),
                ),
                const SizedBox(height: 7),
                Text(
                  open ? 'Start ${widget.node.title}' : widget.node.title,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: open ? FontWeight.w700 : FontWeight.w600,
                    color: locked ? colors.muted : colors.foreground,
                  ),
                ),
                if ((widget.mastery?.level ?? 0) > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: _Levels(colors: colors, tint: aura.mid, level: widget.mastery!.level),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The next lesson calls for attention.
  static Widget _rippled(bool open, Aura aura, Widget orb) => open ? Ripples(color: aura.mid, child: orb) : orb;

  static String _stateWord(NodeState state) => switch (state) {
        NodeState.locked => 'locked',
        NodeState.open => 'ready to start',
        NodeState.due => 'ready to review',
        NodeState.resting => 'done',
        NodeState.mastered => 'mastered',
      };
}

class _Levels extends StatelessWidget {
  final AppColors colors;
  final Color tint;
  final int level;

  const _Levels({required this.colors, required this.tint, required this.level});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < Mastery.maxLevel; i++)
          Container(
            width: 10,
            height: 4,
            margin: const EdgeInsets.symmetric(horizontal: 1),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              color: i < level ? tint : colors.foreground.withValues(alpha: 0.13),
            ),
          ),
      ],
    );
  }
}

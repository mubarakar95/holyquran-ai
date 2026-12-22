import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/journey/curriculum.dart';
import '../../core/journey/review.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/journey_provider.dart';
import '../../providers/settings_provider.dart';
import '../practice/plan_screen.dart';
import 'lesson_screen.dart';

const _nodeHeight = 116.0;
const _stageHeight = 66.0;
const _cardHeight = 88.0;

/// The learning path of the plan: its stages, one coin for each lesson.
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
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PlanScreen()));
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

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(backgroundColor: colors.wash, title: const Text('Learning path')),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [colors.wash, colors.background],
            stops: const [0, 0.5],
          ),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 4, AppSpace.gutter, AppSpace.gap),
              child: _PlanTicket(colors: colors, journey: journey, onEdit: _editPlan),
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
                  JourneyNode node => _Coin(
                      colors: colors,
                      node: node,
                      state: states[node.id] ?? NodeState.locked,
                      mastery: journey.mastery[node.id],
                      // A slow curve, so the column reads as a path.
                      lean: 0.42 * sin(places[node.id]! * pi / 3),
                    ),
                  _ => const SizedBox.shrink(),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The plan at the head of its path, with a stub to change it.
class _PlanTicket extends StatelessWidget {
  final AppColors colors;
  final JourneyState journey;
  final VoidCallback onEdit;

  const _PlanTicket({required this.colors, required this.journey, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final finish = journey.finishDate(now);
    final faint = colors.onHero.withValues(alpha: 0.72);
    return Material(
      color: colors.hero,
      borderRadius: BorderRadius.circular(AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: _cardHeight,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      planName(journey.plan),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.display(colors.onHero, size: 23),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${journey.nodesStarted} of ${journey.allNodes.length} lessons'
                      '${finish == null ? '' : ', by ${shortDate(finish, now)}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13.5, color: faint),
                    ),
                  ],
                ),
              ),
            ),
            CustomPaint(size: const Size(1.5, _cardHeight), painter: _Perforation(faint)),
            Semantics(
              button: true,
              label: 'Change plan',
              child: InkWell(
                onTap: onEdit,
                child: SizedBox(width: 66, child: Icon(Icons.edit_calendar_rounded, color: colors.onHero, size: 26)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Perforation extends CustomPainter {
  final Color color;
  const _Perforation(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    for (var y = 3.0; y < size.height; y += 8) {
      canvas.drawLine(Offset(0, y), Offset(0, y + 4), paint);
    }
  }

  @override
  bool shouldRepaint(_Perforation old) => old.color != color;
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

/// One lesson on the path: a thick coin that sinks when pressed.
class _Coin extends StatefulWidget {
  final AppColors colors;
  final JourneyNode node;
  final NodeState state;
  final Mastery? mastery;
  final double lean;

  const _Coin({
    required this.colors,
    required this.node,
    required this.state,
    required this.mastery,
    required this.lean,
  });

  @override
  State<_Coin> createState() => _CoinState();
}

class _CoinState extends State<_Coin> {
  static const _size = 60.0;
  static const _depth = 6.0;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final state = widget.state;
    final locked = state == NodeState.locked;
    final open = state == NodeState.open;
    final (Color face, IconData icon) = switch (state) {
      NodeState.locked => (Color.alphaBlend(colors.border, colors.surface), Icons.lock_rounded),
      NodeState.open => (colors.accent, Icons.play_arrow_rounded),
      NodeState.due => (AppTint.recent, Icons.replay_rounded),
      NodeState.resting => (colors.accent, Icons.check_rounded),
      NodeState.mastered => (colors.accent, Icons.star_rounded),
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
              : () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LessonScreen(node: widget.node))),
          child: SizedBox(
            width: 170,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.topCenter,
                  children: [
                    if (open)
                      Positioned(
                        top: -5,
                        child: Container(
                          width: _size + 12,
                          height: _size + _depth + 10,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(_size),
                            border: Border.all(color: colors.accent.withValues(alpha: 0.35), width: 3),
                          ),
                        ),
                      ),
                    Container(
                      width: _size,
                      height: _size + _depth,
                      decoration: BoxDecoration(
                        color: colors.lip(face),
                        borderRadius: BorderRadius.circular(_size / 2 + _depth / 2),
                      ),
                    ),
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 70),
                      top: _down ? _depth - 1 : 0,
                      child: Container(
                        width: _size,
                        height: _size,
                        decoration: BoxDecoration(color: face, shape: BoxShape.circle),
                        child: Icon(
                          icon,
                          size: 30,
                          color: locked
                              ? colors.muted
                              : state == NodeState.due
                                  ? Colors.white
                                  : colors.onAccent,
                        ),
                      ),
                    ),
                  ],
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
                    color: open
                        ? colors.accent
                        : locked
                            ? colors.muted
                            : colors.foreground,
                  ),
                ),
                if ((widget.mastery?.level ?? 0) > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: _Levels(colors: colors, level: widget.mastery!.level),
                  ),
              ],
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

class _Levels extends StatelessWidget {
  final AppColors colors;
  final int level;

  const _Levels({required this.colors, required this.level});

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
              color: i < level ? colors.accent : colors.border,
            ),
          ),
      ],
    );
  }
}

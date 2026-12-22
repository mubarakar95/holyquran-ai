import 'package:flutter/material.dart';

import '../common/light.dart';
import '../common/motion.dart';

/// Shows one of [children] and keeps the rest as they were. The light of a new
/// one spreads over the last, and what is on it comes in by itself.
class TabStage extends StatefulWidget {
  final int index;
  final List<Widget> children;

  /// The tab that opens and closes at once: the mushaf, which is only there
  /// while it is read.
  final int still;

  const TabStage({super.key, required this.index, required this.children, required this.still});

  @override
  State<TabStage> createState() => _TabStageState();
}

class _TabStageState extends State<TabStage> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this, duration: const Duration(milliseconds: 460), value: 1);
  late int _last = widget.index;

  @override
  void didUpdateWidget(TabStage old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    _last = old.index;
    if (Ambient.moves(context) && widget.index != widget.still && old.index != widget.still) {
      _turn.forward(from: 0);
    } else {
      _turn.value = 1;
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _turn,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_turn.value);
          return Stack(
            fit: StackFit.expand,
            children: [
              for (var i = 0; i < widget.children.length; i++)
                if (i != widget.index) _place(i, leaving: i == _last && t < 1),
              _place(widget.index, showing: true, opacity: t),
            ],
          );
        },
      );

  Widget _place(int i, {bool showing = false, bool leaving = false, double opacity = 1}) => Offstage(
        key: ValueKey(i),
        offstage: !showing && !leaving,
        child: TickerMode(
          enabled: showing || leaving,
          child: IgnorePointer(
            ignoring: !showing,
            child: ExcludeFocus(
              excluding: !showing,
              child: Opacity(
                opacity: opacity,
                child: TabShowing(showing: showing, child: widget.children[i]),
              ),
            ),
          ),
        ),
      );
}

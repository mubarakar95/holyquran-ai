import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import 'light.dart';

/// What is written on a card of an [AuraDeck], unseen while others lie on it.
class DeckInk extends StatelessWidget {
  final Widget child;
  const DeckInk({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: context.dependOnInheritedWidgetOfExactType<_Shown>()?.shown ?? 1,
        child: child,
      );
}

class _Shown extends InheritedWidget {
  final double shown;
  const _Shown({required this.shown, required super.child});

  @override
  bool updateShouldNotify(_Shown old) => old.shown != shown;
}

/// Cards in a pile, each as wide as the page's other cards. A swipe throws the
/// top one aside and the next rises into its place; the one thrown goes to the
/// bottom of the pile. A swipe back brings the last one home.
class AuraDeck extends StatefulWidget {
  final int count;
  final double height;
  final Widget Function(BuildContext context, int index) builder;

  /// The card now on top.
  final ValueChanged<int>? onFront;

  /// Read out as the name of the whole pile.
  final String semantics;

  const AuraDeck({
    super.key,
    required this.count,
    required this.height,
    required this.builder,
    required this.semantics,
    this.onFront,
  });

  /// How far each card shows below the one on it.
  static const peek = 13.0;
  static const _under = 2;

  @override
  State<AuraDeck> createState() => AuraDeckState();
}

class AuraDeckState extends State<AuraDeck> with SingleTickerProviderStateMixin {
  /// Counts the cards thrown; between whole numbers one is on its way.
  late final _at = AnimationController.unbounded(vsync: this);
  double _width = 1;
  double _grip = 0;
  double _from = 0;
  int _front = 0;

  /// Kept, so that a swipe moves cards without building them anew.
  final _cards = <int, Widget>{};

  static final _spring = SpringDescription.withDampingRatio(mass: 1, stiffness: 190, ratio: 0.82);

  @override
  void initState() {
    super.initState();
    _at.addListener(_note);
  }

  @override
  void didUpdateWidget(AuraDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    _cards.clear();
  }

  @override
  void dispose() {
    _at.dispose();
    super.dispose();
  }

  void _note() {
    final front = _at.value.round() % widget.count;
    if (front == _front) return;
    _front = front;
    if (widget.count > 1) HapticFeedback.lightImpact();
    widget.onFront?.call(front);
  }

  /// Turns the pile by [step] cards.
  void turn(int step) => _settle(_at.value.roundToDouble() + step, 0);

  void _settle(double to, double velocity) {
    if (!Ambient.moves(context)) {
      _at.value = to;
      return;
    }
    _at.animateWith(SpringSimulation(_spring, _at.value, to, velocity));
  }

  void _start(DragStartDetails d) {
    _at.stop();
    _from = _at.value.roundToDouble();
    // Held low, a card swings the other way.
    _grip = (d.localPosition.dy / widget.height * 2 - 1).clamp(-1, 1);
  }

  void _drag(DragUpdateDetails d) {
    // A lone card only strains at its place.
    final give = widget.count == 1 ? 0.16 : 1.0;
    _at.value = (_at.value - d.primaryDelta! / _width * give).clamp(_from - 1, _from + 1);
  }

  void _end(DragEndDetails d) {
    final speed = -(d.primaryVelocity ?? 0) / _width;
    var to = _from;
    if (widget.count > 1) {
      final moved = _at.value - _from;
      if (moved > 0.28 || (speed > 0.9 && moved > 0)) to = _from + 1;
      if (moved < -0.28 || (speed < -0.9 && moved < 0)) to = _from - 1;
    }
    _settle(to, speed.clamp(-6, 6));
  }

  @override
  Widget build(BuildContext context) {
    final under = min(widget.count - 1, AuraDeck._under);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.semantics,
      onIncrease: widget.count > 1 ? () => turn(1) : null,
      onDecrease: widget.count > 1 ? () => turn(-1) : null,
      value: widget.count > 1 ? '${_front + 1} of ${widget.count}' : null,
      increasedValue: widget.count > 1 ? '${(_front + 1) % widget.count + 1} of ${widget.count}' : null,
      decreasedValue: widget.count > 1 ? '${(_front - 1) % widget.count + 1} of ${widget.count}' : null,
      child: SizedBox(
        height: widget.height + under * AuraDeck.peek,
        child: LayoutBuilder(
          builder: (context, box) {
            _width = box.maxWidth;
            return GestureDetector(
              onHorizontalDragStart: _start,
              onHorizontalDragUpdate: _drag,
              onHorizontalDragEnd: _end,
              onHorizontalDragCancel: () => _settle(_at.value.roundToDouble(), 0),
              child: AnimatedBuilder(animation: _at, builder: (context, _) => _pile(context, under)),
            );
          },
        ),
      ),
    );
  }

  Widget _pile(BuildContext context, int under) {
    final at = _at.value;
    // The one being thrown, the one on top, those under it, and one more that
    // is coming up from beneath.
    final first = at.floor();
    _cards.removeWhere((slot, _) => slot < first || slot > first + under + 1);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var slot = first + under + (widget.count > 1 ? 1 : 0); slot >= first; slot--)
          _card(context, slot, slot - at, under),
      ],
    );
  }

  Widget _card(BuildContext context, int slot, double depth, int under) {
    final thrown = max(0.0, -depth);
    final below = max(0.0, depth);
    final seen = thrown > 0 ? (1 - (thrown - 0.72) / 0.28).clamp(0.0, 1.0) : (under + 1 - below).clamp(0.0, 1.0);
    final swing = Curves.easeOut.transform(thrown.clamp(0, 1));
    return Positioned(
      key: ValueKey(slot),
      left: 0,
      right: 0,
      top: 0,
      height: widget.height,
      child: IgnorePointer(
        ignoring: depth.abs() > 0.5,
        child: ExcludeSemantics(
          excluding: depth.abs() > 0.5,
          child: Opacity(
            opacity: seen,
            child: Transform(
              alignment: Alignment.bottomCenter,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0009)
                ..translateByDouble(-thrown * _width * 1.12, below * AuraDeck.peek - 26 * sin(swing * pi), 0, 1)
                ..rotateZ(0.13 * swing * (_grip > 0.25 ? 1 : -1))
                ..rotateY(0.55 * swing)
                ..scaleByDouble(1 - 0.055 * below, 1 - 0.055 * below, 1, 1),
              child: _Shown(
                shown: (1 - below * 1.7).clamp(0.0, 1.0),
                child: _cards[slot] ??= widget.builder(context, slot % widget.count),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One bead for each card of a pile. The one on top is drawn out and full of
/// its colour.
class DeckBeads extends StatelessWidget {
  final List<Color> colours;
  final int front;
  final Color idle;
  final ValueChanged<int> onTurn;

  const DeckBeads({super.key, required this.colours, required this.front, required this.idle, required this.onTurn});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final (i, colour) in colours.indexed)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTurn(i - front),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: Ambient.moves(context) ? 420 : 0),
                    curve: Curves.easeOutBack,
                    width: i == front ? 30 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == front ? colour : idle,
                      borderRadius: BorderRadius.circular(4),
                      boxShadow: [
                        if (i == front) BoxShadow(color: colour.withValues(alpha: 0.55), blurRadius: 9),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

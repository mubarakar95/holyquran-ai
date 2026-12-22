import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import 'aura.dart';
import 'light.dart';

/// A spring that arrives with a little life in it.
final lively = SpringDescription.withDampingRatio(mass: 1, stiffness: 260, ratio: 0.78);

/// Whether the tab around it is the one showing. What is in it comes in again
/// each time it is.
class TabShowing extends InheritedWidget {
  final bool showing;
  const TabShowing({super.key, required this.showing, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<TabShowing>()?.showing ?? true;

  @override
  bool updateShouldNotify(TabShowing old) => old.showing != showing;
}

/// Knows when its screen came up, so that what is there from the start comes in
/// one after another, and what is scrolled to comes in at once.
class RevealGroup extends StatefulWidget {
  final Widget child;
  const RevealGroup({super.key, required this.child});

  @override
  State<RevealGroup> createState() => _RevealGroupState();
}

class _RevealGroupState extends State<RevealGroup> {
  Duration _since = SchedulerBinding.instance.currentSystemFrameTimeStamp;
  bool _showing = false;

  bool get opening =>
      SchedulerBinding.instance.currentSystemFrameTimeStamp - _since < const Duration(milliseconds: 250);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final showing = TabShowing.of(context);
    if (showing && !_showing) _since = SchedulerBinding.instance.currentSystemFrameTimeStamp;
    _showing = showing;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Brings its child in: up, out of a slight tilt, and into the light.
class Reveal extends StatefulWidget {
  /// Its place among what opens with the screen.
  final int order;
  final Widget child;
  const Reveal({super.key, this.order = 0, required this.child});

  /// [children], each in its turn.
  static List<Widget> all(List<Widget> children) => [
        for (final (i, child) in children.indexed) child is SizedBox ? child : Reveal(order: i, child: child),
      ];

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  static const _each = 620;
  static const _apart = 60;

  AnimationController? _in;
  Animation<double> _way = kAlwaysCompleteAnimation;
  bool _showing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final showing = TabShowing.of(context);
    final comesIn = showing && !_showing;
    _showing = showing;
    if (!comesIn || !Ambient.moves(context)) return;

    final opening = context.findAncestorStateOfType<_RevealGroupState>()?.opening ?? true;
    final wait = opening ? min(widget.order, 9) * _apart : 0;
    final all = wait + _each;
    final controller = _in ??= AnimationController(vsync: this);
    controller.duration = Duration(milliseconds: all);
    _way = CurvedAnimation(parent: controller, curve: Interval(wait / all, 1, curve: Curves.easeOutQuint));
    controller.forward(from: 0);
  }

  @override
  void dispose() {
    _in?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _way,
        child: widget.child,
        builder: (context, child) {
          final left = 1 - _way.value;
          return Opacity(
            opacity: (_way.value * 1.6).clamp(0, 1),
            child: Transform(
              alignment: Alignment.topCenter,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0011)
                ..translateByDouble(0, 46 * left, 0, 1)
                ..rotateX(-0.34 * left)
                ..scaleByDouble(1 - 0.05 * left, 1 - 0.05 * left, 1, 1),
              child: child,
            ),
          );
        },
      );
}

/// Lets a list fade out at its foot, where a button stands under it.
class FadeFoot extends StatelessWidget {
  final Widget child;

  /// How much of the foot is left empty, for what floats over it.
  final double clear;
  const FadeFoot({super.key, this.clear = 0, required this.child});

  @override
  Widget build(BuildContext context) => ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (box) {
          final end = 1 - clear / max(1, box.height);
          return LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: const [Colors.white, Colors.white, Color(0x00FFFFFF)],
            stops: [0, (end - 30 / max(1, box.height)).clamp(0, 1), end.clamp(0, 1)],
          ).createShader(box);
        },
        child: child,
      );
}

/// Builds with a value that runs up to [value], from nothing at first.
class Grow extends StatelessWidget {
  final double value;
  final Widget Function(BuildContext context, double value) builder;
  const Grow({super.key, required this.value, required this.builder});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: Ambient.moves(context) ? 0 : value, end: value),
        duration: Ambient.moves(context) ? const Duration(milliseconds: 1300) : Duration.zero,
        curve: Curves.easeOutQuart,
        builder: (context, value, _) => builder(context, value),
      );
}

/// Where the last press fell, for the screen it opens to grow from.
abstract final class PressedAt {
  static Rect? _rect;
  static double _radius = 0;
  static Color? _colour;
  static final _since = Stopwatch()..start();

  /// Notes the box of [context], [radius] round and filled with [colour].
  static void note(BuildContext context, {required double radius, Color? colour}) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    _rect = MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
    _radius = radius;
    _colour = colour;
    _since.reset();
  }

  static ({Rect rect, double radius, Color? colour})? take() {
    final rect = _rect;
    _rect = null;
    if (rect == null || _since.elapsed > const Duration(milliseconds: 1500)) return null;
    return (rect: rect, radius: _radius, colour: _colour);
  }
}

/// Opens a screen out of the card that was pressed, and closes it back into it.
/// A drag from the left edge still goes back.
class OpenRoute<T> extends PageRoute<T> with CupertinoRouteTransitionMixin<T> {
  final WidgetBuilder builder;
  final _from = PressedAt.take();

  OpenRoute({required this.builder, super.settings});

  @override
  Widget buildContent(BuildContext context) => builder(context);

  @override
  String? get title => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 560);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 400);

  // The page beneath keeps still while this one grows over it.
  @override
  DelegatedTransitionBuilder? get delegatedTransition => null;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final dragging = popGestureInProgress;
    // Keeps the drag from the edge, and slides only while it lasts.
    final page = CupertinoRouteTransitionMixin.buildPageTransitions<T>(
      this,
      context,
      dragging ? animation : kAlwaysCompleteAnimation,
      kAlwaysDismissedAnimation,
      child,
    );
    return _Opening(
      animation: dragging ? kAlwaysCompleteAnimation : animation,
      from: _from,
      plain: !Ambient.moves(context),
      child: page,
    );
  }
}

class _Opening extends StatelessWidget {
  final Animation<double> animation;
  final ({Rect rect, double radius, Color? colour})? from;
  final bool plain;
  final Widget child;

  const _Opening({required this.animation, required this.from, required this.plain, required this.child});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (context, child) {
            final raw = animation.value;
            final t = plain ? 1.0 : Curves.easeInOutCubicEmphasized.transform(raw);
            final page = Offset.zero & box.biggest;
            final start =
                from?.rect ?? Rect.fromCenter(center: page.center, width: page.width * 0.86, height: page.height * 0.8);
            final rect = Rect.lerp(start, page, t)!;
            final done = raw == 1 || plain;
            final radius = Tween(begin: from?.radius ?? 48.0, end: 48.0).transform(t);
            return Stack(
              children: [
                if (!done)
                  Positioned.fill(
                    child: IgnorePointer(child: ColoredBox(color: Colors.black.withValues(alpha: 0.28 * t))),
                  ),
                Positioned.fill(
                  child: ClipPath(
                    clipper: _Window(done ? null : rect, radius),
                    child: Opacity(
                      opacity: plain ? raw : (from == null ? (raw * 3).clamp(0, 1) : 1),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // The page rides in on the card's own middle.
                          Transform(
                            transform: done
                                ? Matrix4.identity()
                                : (Matrix4.translationValues(rect.left, rect.top, 0)
                                  ..scaleByDouble(rect.width / page.width, rect.width / page.width, 1, 1)),
                            child: child,
                          ),
                          if (!done && from?.colour != null)
                            IgnorePointer(
                              child: ColoredBox(
                                color: from!.colour!
                                    .withValues(alpha: 1 - Curves.easeOut.transform((raw * 2.2).clamp(0, 1))),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );
}

class _Window extends CustomClipper<Path> {
  final Rect? rect;
  final double radius;
  const _Window(this.rect, this.radius);

  @override
  Path getClip(Size size) {
    final rect = this.rect;
    if (rect == null) return Path()..addRect(Offset.zero & size);
    return Path()
      ..addRSuperellipse(
        RSuperellipse.fromRectAndRadius(rect, Radius.circular(min(radius, rect.shortestSide / 2))),
      );
  }

  @override
  bool shouldReclip(_Window old) => old.rect != rect || old.radius != radius;
}

/// Gives under a finger, and springs back.
class Springy extends StatefulWidget {
  final double radius;
  final Color? colour;
  final bool enabled;
  final Widget child;

  const Springy({super.key, this.radius = AppRadius.card, this.colour, this.enabled = true, required this.child});

  @override
  State<Springy> createState() => _SpringyState();
}

class _SpringyState extends State<Springy> {
  bool _down = false;

  void _press(bool down) {
    if (!widget.enabled) return;
    if (down) PressedAt.note(context, radius: widget.radius, colour: widget.colour);
    setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _press(true),
        onPointerUp: (_) => _press(false),
        onPointerCancel: (_) => _press(false),
        child: AnimatedScale(
          scale: _down && Ambient.moves(context) ? 0.96 : 1,
          duration: Duration(milliseconds: _down ? 110 : 420),
          curve: _down ? Curves.easeOut : Curves.elasticOut,
          child: widget.child,
        ),
      );
}

/// Throws a handful of nuqtas into the air, once, when something went well.
class Burst extends StatefulWidget {
  final bool on;
  final Widget child;
  const Burst({super.key, this.on = true, required this.child});

  @override
  State<Burst> createState() => _BurstState();
}

class _BurstState extends State<Burst> with SingleTickerProviderStateMixin {
  late final _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun || !widget.on || !Ambient.moves(context)) return;
    _begun = true;
    HapticFeedback.mediumImpact();
    _fly.forward();
  }

  @override
  void dispose() {
    _fly.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(foregroundPainter: _BurstPainter(_fly), child: widget.child);
}

class _BurstPainter extends CustomPainter {
  final Animation<double> fly;
  _BurstPainter(this.fly) : super(repaint: fly);

  static const _count = 46;
  static final _inks = [Aura.needle, Aura.orchid.mid, Aura.sky.glow, Aura.clay.glow, Colors.white, Aura.sage.glow];

  @override
  void paint(Canvas canvas, Size size) {
    if (fly.value == 0 || fly.value == 1) return;
    final random = Random(7);
    final seconds = fly.value * 2.6;
    for (var i = 0; i < _count; i++) {
      final way = -pi / 2 + (random.nextDouble() - 0.5) * 2.7;
      final speed = 190 + random.nextDouble() * 330;
      final spin = (random.nextDouble() - 0.5) * 9;
      final half = 3.0 + random.nextDouble() * 4.5;
      // Air slows them, and they come down.
      final reach = (1 - exp(-2.1 * seconds)) / 2.1;
      final at =
          size.center(Offset.zero) + Offset(cos(way), sin(way)) * speed * reach + Offset(0, 110 * seconds * seconds);
      final turn = spin * seconds;
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(turn * 0.35);
      // Seen edge on as they tumble.
      canvas.scale(max(0.12, cos(turn).abs()), 1);
      canvas.drawPath(
        Path()
          ..moveTo(0, -half * 1.15)
          ..lineTo(half, 0)
          ..lineTo(0, half * 1.15)
          ..lineTo(-half, 0)
          ..close(),
        Paint()..color = _inks[i % _inks.length].withValues(alpha: ((1 - fly.value) * 2.4).clamp(0, 1)),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => false;
}

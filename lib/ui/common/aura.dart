import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../core/theme/app_theme.dart';
import 'light.dart';
import 'motion.dart';
import 'qalam.dart';

/// A colour of light: a pastel ground from [shift] to [edge], burning through
/// [mid] to a corona of [glow] around a dark [core]. Words sit on the pastel in
/// [ink]; gauges sit on the core in white and [needle].
class Aura {
  final Color edge;
  final Color shift;
  final Color mid;
  final Color glow;
  final Color core;

  const Aura({required this.edge, required this.shift, required this.mid, required this.glow, required this.core});

  static const ink = Color(0xFF1E141C);
  static const needle = Color(0xFFF9F27A);

  static const orchid = Aura(
    edge: Color(0xFFF3B4DC),
    shift: Color(0xFFCFC4FF),
    mid: Color(0xFFE62E92),
    glow: Color(0xFFFFB38A),
    core: Color(0xFF35093A),
  );
  static const clay = Aura(
    edge: Color(0xFFFFB391),
    shift: Color(0xFFFFD0DC),
    mid: Color(0xFFF0541C),
    glow: Color(0xFFFFD36B),
    core: Color(0xFF430C2E),
  );
  static const sage = Aura(
    edge: Color(0xFFA5DFC4),
    shift: Color(0xFFC2E3FA),
    mid: Color(0xFF189A78),
    glow: Color(0xFFD9FF9E),
    core: Color(0xFF07182F),
  );
  static const sky = Aura(
    edge: Color(0xFFA9C2FF),
    shift: Color(0xFFDCCBFF),
    mid: Color(0xFF2A57F0),
    glow: Color(0xFF7FF0FF),
    core: Color(0xFF090C42),
  );

  /// Orange with a cool heart.
  static const spark = Aura(
    edge: Color(0xFFFFB28C),
    shift: Color(0xFFFFC4DA),
    mid: Color(0xFFF4713C),
    glow: Color(0xFFFFE59A),
    core: Color(0xFF2740DB),
  );

  /// The end of a day, for the plan.
  static const sunset = Aura(
    edge: Color(0xFFFFA68C),
    shift: Color(0xFFC3A9E0),
    mid: Color(0xFFD9447A),
    glow: Color(0xFFFFCF8F),
    core: Color(0xFF4B1546),
  );

  /// The capsule a card's main action sits on.
  Color get dusk => Color.lerp(mid, core, 0.72)!;

  static Aura lerp(Aura from, Aura to, double t) => Aura(
        edge: Color.lerp(from.edge, to.edge, t)!,
        shift: Color.lerp(from.shift, to.shift, t)!,
        mid: Color.lerp(from.mid, to.mid, t)!,
        glow: Color.lerp(from.glow, to.glow, t)!,
        core: Color.lerp(from.core, to.core, t)!,
      );
}

/// Where the blurred core lies in an [AuraCard]. This one goes by shares of
/// the card.
class AuraCore {
  final Alignment at;

  /// The core's size as shares of the card's width and height. The middle
  /// colour spreads around it.
  final double width;
  final double height;

  const AuraCore({this.at = Alignment.center, this.width = 0.5, this.height = 0.3});

  Rect within(Size card) =>
      Rect.fromCenter(center: at.alongSize(card), width: card.width * width, height: card.height * height);
}

/// A core that fills the card but for [margin], under words of any length.
class AuraInset extends AuraCore {
  final double margin;
  const AuraInset(this.margin);

  @override
  Rect within(Size card) => Rect.fromCenter(
        center: card.center(Offset.zero),
        width: max(20, card.width - margin * 2),
        height: max(20, card.height - margin * 2),
      );
}

/// A core of a set size behind something of a set place, [y] from the top.
/// Without [x] it is centred.
class AuraSpot extends AuraCore {
  final double? x;
  final double y;
  final Size size;
  const AuraSpot({this.x, required this.y, required this.size});

  @override
  Rect within(Size card) =>
      Rect.fromCenter(center: Offset(x ?? card.width / 2, y), width: size.width, height: size.height);
}

/// A pane of coloured glass, lit from behind by an [Aura]. Pressed, it tips
/// under the finger and its light leans that way.
class AuraCard extends StatefulWidget {
  final Aura aura;

  /// Null for a pane with no light behind it.
  final AuraCore? core;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  /// Lets a trace of the page through. Off where cards lie on one another.
  final bool clear;

  const AuraCard({
    super.key,
    required this.aura,
    required this.child,
    this.core = const AuraCore(),
    this.padding = const EdgeInsets.all(16),
    this.radius = AppRadius.card,
    this.onTap,
    this.clear = true,
  });

  @override
  State<AuraCard> createState() => _AuraCardState();
}

class _AuraCardState extends State<AuraCard> with SingleTickerProviderStateMixin {
  late final _press = AnimationController(vsync: this, upperBound: 1.4);
  final _shader = Light.aura?.fragmentShader();
  Offset _touch = Offset.zero;
  Size _size = Size.zero;

  void _hold(PointerEvent event) {
    _touch = event.localPosition;
    if (event is! PointerDownEvent) return;
    _size = context.size ?? Size.zero;
    if (widget.onTap != null) PressedAt.note(context, radius: widget.radius, colour: widget.aura.edge);
    if (Ambient.moves(context)) _press.animateTo(1, duration: const Duration(milliseconds: 170), curve: Curves.easeOut);
  }

  void _release(PointerEvent _) {
    if (_press.value > 0) _press.animateWith(SpringSimulation(lively, _press.value, 0, 0));
  }

  @override
  void dispose() {
    _press.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(widget.radius);
    final card = Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: AuraPainter(
                aura: widget.aura,
                core: widget.core,
                radius: widget.radius,
                shader: _shader,
                alpha: widget.clear ? 0.9 : 1,
                touch: () => _touch,
                press: _press,
                repaint: Listenable.merge([Ambient.of(context), _press]),
              ),
            ),
          ),
        ),
        Material(
          type: MaterialType.transparency,
          shape: RoundedSuperellipseBorder(borderRadius: corners),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            splashColor: Colors.white.withValues(alpha: 0.25),
            highlightColor: Colors.transparent,
            child: Padding(padding: widget.padding, child: widget.child),
          ),
        ),
      ],
    );
    if (widget.onTap == null) return card;
    return Semantics(
      container: true,
      button: true,
      child: Listener(
        onPointerDown: _hold,
        onPointerMove: _hold,
        onPointerUp: _release,
        onPointerCancel: _release,
        child: AnimatedBuilder(
          animation: _press,
          child: card,
          builder: (context, child) {
            final press = _press.value;
            final x = _size.isEmpty ? 0.0 : (_touch.dx / _size.width - 0.5).clamp(-0.5, 0.5);
            final y = _size.isEmpty ? 0.0 : (_touch.dy / _size.height - 0.5).clamp(-0.5, 0.5);
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0012)
                ..rotateX(-y * 0.16 * press)
                ..rotateY(x * 0.16 * press)
                ..scaleByDouble(1 - 0.028 * press, 1 - 0.028 * press, 1, 1),
              child: child,
            );
          },
        ),
      ),
    );
  }
}

/// Paints an [Aura]: the light it throws on the page, the glass, and its rim.
class AuraPainter extends CustomPainter {
  final Aura aura;
  final AuraCore? core;
  final double radius;
  final ui.FragmentShader? shader;
  final double alpha;
  final Offset Function()? touch;
  final Animation<double>? press;

  /// How much light falls on the page around it.
  final double cast;

  AuraPainter({
    required this.aura,
    required this.core,
    required this.radius,
    required this.shader,
    this.alpha = 1,
    this.touch,
    this.press,
    this.cast = 1,
    super.repaint,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final area = Offset.zero & size;
    final pane = RSuperellipse.fromRectAndRadius(area, Radius.circular(min(radius, size.shortestSide / 2)));
    final press = this.press?.value ?? 0;
    if (cast > 0) {
      castAround(
        canvas,
        pane,
        Color.lerp(aura.mid, aura.edge, 0.35)!.withValues(alpha: 0.42 * cast),
        drop: 7 - 4 * press,
      );
    }
    canvas.save();
    canvas.clipRSuperellipse(pane);
    final heart = core?.within(size);
    // Tall cards would blur their light away.
    final spread = min(size.shortestSide, 340.0);
    final shader = this.shader;
    if (shader == null) {
      _plain(canvas, area, heart, spread);
    } else {
      final set = Uniforms(shader)
        ..offset(Offset(size.width, size.height))
        ..number(Ambient.instance.time)
        ..offset(touch?.call() ?? Offset.zero)
        ..number(press)
        ..offset(heart?.center ?? Offset.zero)
        ..offset(heart == null ? Offset.zero : Offset(heart.width / 2, heart.height / 2))
        ..number(spread)
        ..number(radius)
        ..number(alpha);
      for (final c in [aura.edge, aura.shift, aura.mid, aura.glow, aura.core]) {
        set.colour(c);
      }
      canvas.drawRect(area, Paint()..shader = shader);
    }
    canvas.restore();
    GlassRim(radius: radius).paint(canvas, size);
  }

  void _plain(Canvas canvas, Rect area, Rect? heart, double spread) {
    canvas.drawRect(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [aura.shift, aura.edge],
        ).createShader(area),
    );
    if (heart == null) return;
    void blot(Color color, double grow, double blur) {
      final rect = heart.inflate(grow / 2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(rect.shortestSide * 0.45)),
        Paint()
          ..color = color
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
      );
    }

    blot(aura.mid.withValues(alpha: 0.55), spread * 0.26, spread * 0.1);
    blot(aura.mid, spread * 0.12, spread * 0.075);
    blot(aura.core, 0, spread * 0.07);
  }

  @override
  bool shouldRepaint(AuraPainter old) =>
      old.aura != aura || old.core != core || old.radius != radius || old.alpha != alpha || old.cast != cast;
}

/// Points down at [tip].
void _pointer(Canvas canvas, Offset tip, Color color, {double size = 9}) {
  canvas.drawPath(
    Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(tip.dx - size * 0.6, tip.dy - size)
      ..lineTo(tip.dx + size * 0.6, tip.dy - size)
      ..close(),
    Paint()..color = color,
  );
}

/// Waves up to [value], then a still line for what is left.
class WaveLine extends StatelessWidget {
  final double value;
  final Color color;
  final List<Color> waves;
  final double height;

  /// For a value that is always moving, such as a recitation: asked for as the
  /// waves are drawn, so its steps cost no drawing of their own. [value] is
  /// shown where the waves stand still.
  final double Function()? live;

  /// Holds the waves still where moving them would draw a whole mushaf page
  /// again each time. They unroll as [value] goes on.
  final bool still;

  const WaveLine({
    super.key,
    required this.value,
    required this.color,
    required this.waves,
    this.height = 44,
    this.live,
    this.still = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget line(BuildContext context, double value) => RepaintBoundary(
          child: CustomPaint(
            size: Size(double.infinity, height),
            painter: _WavePainter(value, color, waves, still ? null : Ambient.of(context), live),
          ),
        );
    final to = value.clamp(0.0, 1.0);
    return live == null && !still ? Grow(value: to, builder: line) : line(context, to);
  }
}

class _WavePainter extends CustomPainter {
  final double value;
  final Color color;
  final List<Color> waves;

  final double Function()? live;

  _WavePainter(this.value, this.color, this.waves, Listenable? clock, [this.live]) : super(repaint: clock);

  @override
  void paint(Canvas canvas, Size size) {
    final value = (live?.call() ?? this.value).clamp(0.0, 1.0);
    final y = size.height / 2;
    final x = 6 + (size.width - 12) * value;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final t = Ambient.instance.time;
    for (final (i, wave) in waves.indexed) {
      if (x < 24) break;
      final path = Path()..moveTo(0, y);
      for (var dx = 0.0; dx <= x; dx += 2) {
        // Swells in the middle and settles at both ends.
        final swell = sin(pi * dx / x);
        path.lineTo(
            dx,
            y +
                sin(dx / 17 + i * 2.1 - t * (1.5 + i * 0.7)) *
                    swell *
                    size.height *
                    ((0.36 - i * 0.08) + 0.05 * sin(t * 0.8 + i)));
      }
      canvas.drawPath(
        path,
        line
          ..strokeWidth = 1.8
          ..color = wave,
      );
    }
    canvas.drawLine(
      Offset(0, y),
      Offset(size.width, y),
      Paint()
        ..strokeWidth = 1.4
        ..shader = LinearGradient(
          colors: [color.withValues(alpha: 0.12), color.withValues(alpha: 0.75), color.withValues(alpha: 0.12)],
          stops: [0, value.clamp(0.02, 0.98), 1],
        ).createShader(Offset.zero & size),
    );
    _pointer(canvas, Offset(x, y - 1), color, size: 11);
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.value != value || old.color != color;
}

/// A line that warms up along its length, with a pointer at [value].
class HeatLine extends StatelessWidget {
  final double value;

  const HeatLine({super.key, required this.value});

  @override
  Widget build(BuildContext context) => Grow(
        value: value.clamp(0.0, 1.0),
        builder: (context, value) => CustomPaint(size: const Size(double.infinity, 24), painter: _HeatPainter(value)),
      );
}

class _HeatPainter extends CustomPainter {
  final double value;
  const _HeatPainter(this.value);

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height * 0.62;
    canvas.drawLine(
      Offset(2, y),
      Offset(size.width - 2, y),
      Paint()
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..shader = const LinearGradient(
          colors: [Color(0x66FFFFFF), Color(0xFFFFD9C7), Color(0xFFFF8A5C), Color(0xFFF0483E)],
        ).createShader(Offset.zero & size),
    );
    _pointer(canvas, Offset(6 + (size.width - 12) * value, y - 1), Aura.needle, size: 10);
  }

  @override
  bool shouldRepaint(_HeatPainter old) => old.value != value;
}

/// A row of dots, the ones in [marked] large and bright.
class DotLine extends StatelessWidget {
  final int count;
  final Set<int> marked;

  const DotLine({super.key, required this.count, required this.marked});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 24,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < count; i++)
              Container(
                width: marked.contains(i) ? 9 : 5,
                height: marked.contains(i) ? 9 : 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: marked.contains(i) ? Aura.needle : Colors.white,
                ),
              ),
          ],
        ),
      );
}

/// Thin upright bars, each as tall as its share, 0 to 1. The pointer stands
/// over [at].
class BarLine extends StatelessWidget {
  final List<double> shares;
  final int at;

  const BarLine({super.key, required this.shares, required this.at});

  @override
  Widget build(BuildContext context) => Grow(
        value: 1,
        builder: (context, grown) =>
            CustomPaint(size: const Size(double.infinity, 38), painter: _BarPainter(shares, at, grown)),
      );
}

class _BarPainter extends CustomPainter {
  final List<double> shares;
  final int at;

  /// The bars rise from the left as this goes from 0 to 1.
  final double grown;
  const _BarPainter(this.shares, this.at, this.grown);

  @override
  void paint(Canvas canvas, Size size) {
    const top = 11.0;
    final tall = size.height - top;
    final step = (size.width - 8) / (shares.length - 1);
    final paint = Paint()
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    for (final (i, share) in shares.indexed) {
      final x = 4 + i * step;
      final up = (grown * 2 - i / shares.length).clamp(0.0, 1.0);
      if (up == 0) continue;
      canvas.drawLine(
        Offset(x, size.height - 1),
        Offset(x, size.height - 1 - (tall * 0.7 - 1) * up),
        paint..color = Colors.white.withValues(alpha: 0.45),
      );
      if (share > 0) {
        // The first lesson of a juz should show, however small a part it is.
        canvas.drawLine(
          Offset(x, size.height - 1),
          Offset(x, size.height - 1 - (tall * 0.7 - 1) * max(0.2, share) * up),
          paint
            ..strokeWidth = 2.6
            ..color = Aura.needle,
        );
        paint.strokeWidth = 1.7;
      }
    }
    _pointer(canvas, Offset(4 + at * step * grown, top + 3), Aura.needle, size: 9);
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.shares != shares || old.at != at || old.grown != grown;
}

/// Ticks in a circle around a white knob, bright up to [value].
class Dial extends StatelessWidget {
  final double value;
  final double size;
  final Color color;
  final Widget child;

  const Dial({super.key, required this.value, required this.size, required this.color, required this.child});

  @override
  Widget build(BuildContext context) => Grow(
        value: value.clamp(0.0, 1.0),
        builder: (context, value) =>
            CustomPaint(painter: _DialPainter(value, color, Ambient.of(context)), child: _knob),
      );

  Widget get _knob => SizedBox.square(
        dimension: size,
        child: Center(
          child: Container(
            width: size * 0.54,
            height: size * 0.54,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white, Color(0xFFE6E1EC)],
              ),
              boxShadow: [BoxShadow(color: Color(0x47000000), blurRadius: 12, offset: Offset(0, 5))],
            ),
            child: child,
          ),
        ),
      );
}

class _DialPainter extends CustomPainter {
  final double value;
  final Color color;
  _DialPainter(this.value, this.color, Listenable? clock) : super(repaint: clock);

  @override
  void paint(Canvas canvas, Size size) {
    const ticks = 48;
    final t = Ambient.instance.time;
    final centre = size.center(Offset.zero);
    final outer = size.width / 2 - 1;
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < ticks; i++) {
      final passed = i < (value * ticks).round();
      // A glint that runs around the ticks.
      final glint = pow(0.5 + 0.5 * cos(i * 2 * pi / ticks - t * 0.9), 12).toDouble();
      final way = Offset.fromDirection(-pi / 2 + i * 2 * pi / ticks);
      canvas.drawLine(
        centre + way * outer,
        centre + way * (outer - size.width * ((passed ? 0.11 : 0.07) + 0.035 * glint)),
        paint
          ..strokeWidth = passed ? 2 : 1.2
          ..color = color.withValues(alpha: passed ? 1 : 0.45 + 0.5 * glint),
      );
    }
  }

  @override
  bool shouldRepaint(_DialPainter old) => old.value != value || old.color != color;
}

/// A thin circle with a wavering line over the part that is done.
class WaveRing extends StatelessWidget {
  final double value;
  final double size;
  final Widget child;

  const WaveRing({super.key, required this.value, required this.size, required this.child});

  @override
  Widget build(BuildContext context) => Grow(
        value: value.clamp(0.0, 1.0),
        builder: (context, value) => CustomPaint(
          painter: _RingPainter(value, Ambient.of(context)),
          child: SizedBox.square(dimension: size, child: Center(child: child)),
        ),
      );
}

class _RingPainter extends CustomPainter {
  final double value;
  _RingPainter(this.value, Listenable? clock) : super(repaint: clock);

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.width / 2 - 5;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xB3FFFFFF);
    canvas.drawCircle(centre, radius, paint);
    if (value == 0) return;
    // A start should show, however far there is to go.
    final sweep = 2 * pi * max(0.06, value);
    final path = Path();
    for (var a = 0.0; a <= sweep; a += 0.03) {
      final at = centre + Offset.fromDirection(-pi / 2 + a, radius + sin(a * 9 - Ambient.instance.time * 1.6) * 3.2);
      a == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
    }
    canvas.drawPath(
      path,
      paint
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color = Aura.needle,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value;
}

/// A small ball lit from its core, for lessons on the path.
class AuraOrb extends StatelessWidget {
  final Aura aura;
  final double size;
  final Widget child;

  const AuraOrb({super.key, required this.aura, required this.size, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(color: aura.mid.withValues(alpha: 0.42), blurRadius: size * 0.34, offset: Offset(0, size * 0.1)),
          ],
          gradient: RadialGradient(
            colors: [
              aura.core,
              Color.lerp(aura.core, aura.mid, 0.5)!,
              aura.mid,
              Color.lerp(aura.mid, aura.glow, 0.75)!,
              aura.edge,
            ],
            stops: const [0, 0.42, 0.64, 0.8, 1],
          ),
        ),
        foregroundDecoration: const BoxDecoration(
          shape: BoxShape.circle,
          // Daylight on its shoulder.
          gradient: RadialGradient(
            center: Alignment(-0.45, -0.75),
            radius: 0.62,
            colors: [Color(0x8CFFFFFF), Color(0x00FFFFFF)],
          ),
        ),
        child: child,
      );
}

/// Rings that spread from something waiting to be begun.
class Ripples extends StatelessWidget {
  final Color color;
  final Widget child;
  const Ripples({super.key, required this.color, required this.child});

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _RipplePainter(color, Ambient.of(context)), child: child);
}

class _RipplePainter extends CustomPainter {
  final Color color;
  _RipplePainter(this.color, Listenable? clock) : super(repaint: clock);

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 3; i++) {
      final t = (Ambient.instance.time / 3.2 + i / 3) % 1;
      canvas.drawCircle(
        size.center(Offset.zero),
        size.shortestSide / 2 * (1 + 0.62 * Curves.easeOut.transform(t)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * (1 - t) + 0.4
          ..color = color.withValues(alpha: 0.6 * (1 - t) * min(1, t * 6)),
      );
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.color != color;
}

/// The bead of white glass that says a card can be pressed.
class AuraKnob extends StatelessWidget {
  final IconData icon;
  final double size;

  /// Colours the icon's nuqta.
  final Aura? aura;
  const AuraKnob(this.icon, {super.key, this.size = 44, this.aura});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, Color(0xFFEDE9F2)],
          ),
          boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 9, offset: Offset(0, 3))],
        ),
        child: QalamIcon(icon, size: size * 0.52, color: Aura.ink, nuqta: aura?.mid),
      );
}

/// The plan's card, coloured like the end of a day.
class SunsetCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const SunsetCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});

  @override
  Widget build(BuildContext context) =>
      AuraCard(aura: Aura.sunset, core: null, padding: padding, onTap: onTap, child: child);
}

/// The face of a main button: dusk, with its [aura] coming up at one end.
class LitFace extends StatelessWidget {
  final Aura aura;
  final bool enabled;
  final bool pressed;
  final Widget? child;

  const LitFace({super.key, required this.aura, this.enabled = true, this.pressed = false, required this.child});

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
        duration: const Duration(milliseconds: 260),
        opacity: enabled ? 1 : 0.4,
        child: CustomPaint(
          foregroundPainter: const GlassRim(radius: AppRadius.pill, strength: 0.6),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            decoration: ShapeDecoration(
              shape: const StadiumBorder(),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  aura.core,
                  Color.lerp(aura.dusk, aura.mid, pressed ? 0.3 : 0)!,
                  Color.lerp(aura.dusk, aura.mid, pressed ? 0.75 : 0.45)!,
                ],
                stops: const [0, 0.55, 1],
              ),
            ),
            child: child,
          ),
        ),
      );
}

/// The dusky capsule that acts on an [AuraCard], its sign in a white bead.
class AuraButton extends StatelessWidget {
  final Aura aura;
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  /// Fills the width it is given, its sign at the end.
  final bool wide;

  /// Smaller, to stand in a bar.
  final bool compact;

  const AuraButton({
    super.key,
    required this.aura,
    required this.label,
    required this.onPressed,
    this.icon = Qalam.arrowRight,
    this.wide = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) => Springy(
        radius: AppRadius.pill,
        colour: aura.dusk,
        enabled: onPressed != null,
        child: FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            padding: compact ? const EdgeInsets.fromLTRB(18, 5, 5, 5) : const EdgeInsets.fromLTRB(26, 6, 7, 6),
            minimumSize: Size(0, compact ? 48 : 54),
            tapTargetSize: compact ? MaterialTapTargetSize.shrinkWrap : null,
            backgroundBuilder: (context, states, child) => LitFace(
              aura: aura,
              enabled: !states.contains(WidgetState.disabled),
              pressed: states.contains(WidgetState.pressed),
              child: child,
            ),
          ),
          child: Row(
            mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
            children: [
              Flexible(
                fit: wide ? FlexFit.tight : FlexFit.loose,
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              SizedBox(width: compact ? 12 : 20),
              AuraKnob(icon, size: compact ? 38 : 40, aura: aura),
            ],
          ),
        ),
      );
}

/// A figure set in dots, which gather when it appears and regroup when it
/// changes. Knows digits and , % / only.
class DotNumber extends StatefulWidget {
  final String text;
  final Color color;
  final double height;

  const DotNumber(this.text, {super.key, required this.color, this.height = 38});

  static const _rows = 7;
  static const _shapes = {
    '0': ['.###.', '#...#', '#...#', '#...#', '#...#', '#...#', '.###.'],
    '1': ['..#..', '.##..', '..#..', '..#..', '..#..', '..#..', '.###.'],
    '2': ['.###.', '#...#', '....#', '..##.', '.#...', '#....', '#####'],
    '3': ['.###.', '#...#', '....#', '..##.', '....#', '#...#', '.###.'],
    '4': ['...#.', '..##.', '.#.#.', '#..#.', '#####', '...#.', '...#.'],
    '5': ['#####', '#....', '####.', '....#', '....#', '#...#', '.###.'],
    '6': ['.###.', '#....', '#....', '####.', '#...#', '#...#', '.###.'],
    '7': ['#####', '....#', '...#.', '..#..', '..#..', '.#...', '.#...'],
    '8': ['.###.', '#...#', '#...#', '.###.', '#...#', '#...#', '.###.'],
    '9': ['.###.', '#...#', '#...#', '.####', '....#', '....#', '.###.'],
    ',': ['..', '..', '..', '..', '..', '.#', '#.'],
    '%': ['##..#', '##..#', '...#.', '..#..', '.#...', '#..##', '#..##'],
    '/': ['....#', '....#', '...#.', '..#..', '.#...', '#....', '#....'],
  };

  /// The dots that are on, by column and row.
  static (Set<(int, int)>, int) _read(String text) {
    final on = <(int, int)>{};
    var left = 0;
    for (final c in text.split('')) {
      final glyph = _shapes[c]!;
      for (final (y, row) in glyph.indexed) {
        for (var x = 0; x < row.length; x++) {
          if (row[x] == '#') on.add((left + x, y));
        }
      }
      left += glyph.first.length + 1;
    }
    return (on, left - 1);
  }

  @override
  State<DotNumber> createState() => _DotNumberState();
}

class _DotNumberState extends State<DotNumber> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100), value: 1);
  Set<(int, int)> _was = const {};
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    if (Ambient.moves(context)) _turn.forward(from: 0);
  }

  @override
  void didUpdateWidget(DotNumber old) {
    super.didUpdateWidget(old);
    if (old.text == widget.text) return;
    _was = DotNumber._read(old.text).$1;
    if (Ambient.moves(context)) _turn.forward(from: 0);
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (on, columns) = DotNumber._read(widget.text);
    final step = widget.height / DotNumber._rows;
    return Semantics(
      label: widget.text,
      child: CustomPaint(
        size: Size(columns * step, widget.height),
        painter: _Dots(on, _was, columns, step, widget.color, _turn),
      ),
    );
  }
}

class _Dots extends CustomPainter {
  final Set<(int, int)> on;
  final Set<(int, int)> was;
  final int columns;
  final double step;
  final Color color;
  final Animation<double> turn;

  _Dots(this.on, this.was, this.columns, this.step, this.color, this.turn) : super(repaint: turn);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final dot in turn.value == 1 ? on : on.union(was)) {
      final (x, y) = dot;
      // Each dot waits its turn, across and a little at random.
      final wait = 0.42 * x / max(1, columns) + 0.16 * ((x * 7 + y * 13) % 10) / 10;
      final t = ((turn.value - wait) / 0.42).clamp(0.0, 1.0);
      final share = on.contains(dot) ? (was.contains(dot) ? 1.0 : Curves.easeOutBack.transform(t)) : 1 - t;
      if (share <= 0) continue;
      final fall = on.contains(dot) && !was.contains(dot) ? (1 - Curves.easeOut.transform(t)) * step * 2.4 : 0.0;
      canvas.drawCircle(Offset((x + 0.5) * step, (y + 0.5) * step - fall), step * 0.42 * share, paint);
    }
  }

  @override
  bool shouldRepaint(_Dots old) =>
      old.color != color || old.step != step || old.on.length != on.length || !old.on.containsAll(on);
}

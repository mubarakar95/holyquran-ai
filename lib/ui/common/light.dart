import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/theme/app_theme.dart';
import 'aura.dart';
import 'motion.dart';

/// The slow clock that everything lit keeps time with. It runs only while
/// something on screen is listening.
class Ambient extends ChangeNotifier {
  Ambient._();
  static final instance = Ambient._();

  /// Holds everything still. Tests that wait for the screen to settle set it.
  static bool still = false;

  /// In seconds, and never at a dull start.
  double time = 8;

  /// Enough for light that drifts. A timer and not a ticker: a ticker wakes on
  /// every refresh of the screen, and each time the whole screen is drawn.
  static const _step = Duration(milliseconds: 33);

  Timer? _timer;
  int _listeners = 0;

  bool get running => _timer != null;

  void _tick(Timer _) {
    // The app is out of sight.
    if (!SchedulerBinding.instance.framesEnabled) return;
    time += _step.inMicroseconds / 1e6;
    notifyListeners();
  }

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    if (_listeners++ > 0) return;
    _timer = Timer.periodic(_step, _tick);
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (--_listeners > 0) return;
    _timer?.cancel();
    _timer = null;
  }

  /// The clock for [context], or null where nothing should move: a hidden tab,
  /// a covered screen, or a phone set to reduce motion.
  static Listenable? of(BuildContext context) =>
      moves(context) && TickerMode.valuesOf(context).enabled ? instance : null;

  static bool moves(BuildContext context) => !still && !MediaQuery.disableAnimationsOf(context);
}

/// The two programs that draw light. Until they load, or on a phone that can't
/// run them, painters fall back to plain gradients.
abstract final class Light {
  static ui.FragmentProgram? sky;
  static ui.FragmentProgram? aura;

  static Future<void> load() async {
    try {
      sky = await ui.FragmentProgram.fromAsset('shaders/sky.frag');
      aura = await ui.FragmentProgram.fromAsset('shaders/aura.frag');
    } catch (e) {
      debugPrint('Light falls back to gradients: $e');
    }
  }
}

/// Hands uniforms to a shader in the order it declares them.
class Uniforms {
  final ui.FragmentShader shader;
  int _at = 0;
  Uniforms(this.shader);

  void number(double value) => shader.setFloat(_at++, value);

  void offset(Offset value) {
    number(value.dx);
    number(value.dy);
  }

  void colour(Color value) {
    number(value.r);
    number(value.g);
    number(value.b);
  }
}

/// The four colours of a page, from its top left to its bottom right.
class Sky {
  final Color a;
  final Color b;
  final Color c;
  final Color d;
  const Sky(this.a, this.b, this.c, this.d);

  factory Sky.of(Aura aura, AppColors colors) {
    final day = switch (aura) {
      Aura.clay => const Sky(Color(0xFFFFCDB8), Color(0xFFFFE2AE), Color(0xFFF9C3DC), Color(0xFFD5D2FF)),
      Aura.sage => const Sky(Color(0xFFB5E8DC), Color(0xFFDDF0BC), Color(0xFFB9DCFB), Color(0xFFE3D8FF)),
      Aura.sky => const Sky(Color(0xFFB7CFFF), Color(0xFFDCC8FF), Color(0xFFB4EAF1), Color(0xFFFBD0EA)),
      Aura.spark => const Sky(Color(0xFFFFCBAE), Color(0xFFC9D2FF), Color(0xFFFFC3D6), Color(0xFFFFE7BC)),
      _ => const Sky(Color(0xFFC6CDFF), Color(0xFFFFBFE0), Color(0xFFFFD3B4), Color(0xFFD9CBFF)),
    };
    Color fit(Color c) {
      if (colors.isDark) {
        final hue = HSLColor.fromColor(c);
        return hue.withLightness(0.115).withSaturation(0.62).toColor();
      }
      // Creme keeps the warmth of its paper.
      return colors.background == AppColors.creme.background ? Color.lerp(c, const Color(0xFFF7E7C4), 0.52)! : c;
    }

    return Sky(fit(day.a), fit(day.b), fit(day.c), fit(day.d));
  }

  static Sky lerp(Sky from, Sky to, double t) => Sky(
        Color.lerp(from.a, to.a, t)!,
        Color.lerp(from.b, to.b, t)!,
        Color.lerp(from.c, to.c, t)!,
        Color.lerp(from.d, to.d, t)!,
      );
}

class _SkyPainter extends CustomPainter {
  final AppColors colors;
  final Sky Function() sky;
  final ValueListenable<double> scroll;

  /// Covers only the top, down to here, to hide what scrolls under the clock.
  final double? shade;
  final ui.FragmentShader? shader;

  _SkyPainter({
    required this.colors,
    required this.sky,
    required this.scroll,
    required this.shader,
    this.shade,
    required super.repaint,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sky = this.sky();
    final area = Rect.fromLTWH(0, 0, size.width, shade ?? size.height);
    final shader = this.shader;
    if (shader == null) {
      final page = Offset.zero & size;
      canvas.drawRect(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [sky.a, sky.b, sky.c, sky.d],
          ).createShader(page),
      );
      return;
    }
    final set = Uniforms(shader)
      ..offset(Offset(size.width, size.height))
      ..number(Ambient.instance.time)
      ..number((scroll.value / 2600).clamp(-0.1, 0.9))
      ..number(shade == null ? 0 : shade! * 0.62)
      ..number(shade ?? 0)
      ..number(colors.isDark ? 0.028 : 0.055);
    for (final c in [sky.a, sky.b, sky.c, sky.d]) {
      set.colour(c);
    }
    canvas.drawRect(area, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.colors != colors || old.shader != shader || old.shade != shade;
}

/// The page behind every tab and screen: a gradient that drifts, follows the
/// scroll a little, and turns to the colour of [aura].
class PageWash extends StatefulWidget {
  final AppColors colors;
  final Aura aura;

  /// Hides what scrolls under the clock. For screens without a title bar.
  final bool shade;

  /// Holds the light where it is, behind the mushaf, which would be drawn again
  /// with every drift.
  final bool still;
  final Widget child;

  const PageWash({
    super.key,
    required this.colors,
    this.aura = Aura.orchid,
    this.shade = false,
    this.still = false,
    required this.child,
  });

  @override
  State<PageWash> createState() => _PageWashState();
}

class _PageWashState extends State<PageWash> with SingleTickerProviderStateMixin {
  final _scroll = ValueNotifier(0.0);
  late final _turn = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100), value: 1);
  late Sky _from = Sky.of(widget.aura, widget.colors);
  late Sky _to = _from;
  final _page = Light.sky?.fragmentShader();
  final _top = Light.sky?.fragmentShader();

  Sky get _now => Sky.lerp(_from, _to, Curves.easeInOut.transform(_turn.value));

  @override
  void didUpdateWidget(PageWash old) {
    super.didUpdateWidget(old);
    if (old.aura == widget.aura && old.colors == widget.colors) return;
    _from = _now;
    _to = Sky.of(widget.aura, widget.colors);
    _turn.forward(from: 0);
  }

  @override
  void dispose() {
    _turn.dispose();
    _scroll.dispose();
    _page?.dispose();
    _top?.dispose();
    super.dispose();
  }

  /// The main buttons on a page are lit like the page.
  FilledButtonThemeData _lit(BuildContext context) => FilledButtonThemeData(
        style: Theme.of(context).filledButtonTheme.style?.copyWith(
              foregroundColor: const WidgetStatePropertyAll(Colors.white),
              backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
              backgroundBuilder: (context, states, child) => LitFace(
                aura: widget.aura,
                enabled: !states.contains(WidgetState.disabled),
                pressed: states.contains(WidgetState.pressed),
                child: child,
              ),
            ),
      );

  @override
  Widget build(BuildContext context) {
    final repaint = Listenable.merge([widget.still ? null : Ambient.of(context), _scroll, _turn]);
    final shade = MediaQuery.paddingOf(context).top + 18;
    return RevealGroup(
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              painter:
                  _SkyPainter(colors: widget.colors, sky: () => _now, scroll: _scroll, shader: _page, repaint: repaint),
            ),
          ),
          NotificationListener<ScrollUpdateNotification>(
            onNotification: (n) {
              if (n.metrics.axis == Axis.vertical) _scroll.value = n.metrics.pixels;
              return false;
            },
            child: Theme(
              data: Theme.of(context).copyWith(
                filledButtonTheme: _lit(context),
                textButtonTheme: TextButtonThemeData(
                  style: TextButton.styleFrom(
                    foregroundColor: widget.colors.foreground,
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
              child: Material(type: MaterialType.transparency, child: widget.child),
            ),
          ),
          if (widget.shade)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _SkyPainter(
                      colors: widget.colors,
                      sky: () => _now,
                      scroll: _scroll,
                      shader: _top,
                      shade: shade,
                      repaint: repaint,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Throws a shadow or a glow around [pane] and none under it, where it would
/// show through the glass.
void castAround(Canvas canvas, RSuperellipse pane, Color color, {double drop = 7}) {
  final shape = Path()..addRSuperellipse(pane);
  canvas.save();
  canvas.clipPath(
    Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(pane.outerRect.inflate(48))
      ..addPath(shape, Offset.zero),
  );
  canvas.drawPath(
    shape.shift(Offset(0, drop)),
    Paint()
      ..color = color
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11),
  );
  canvas.restore();
}

/// The lit rim of a pane of glass: white where light falls on it, then a trace
/// of the colours glass splits it into.
class GlassRim extends CustomPainter {
  final double radius;
  final bool dark;
  final double strength;

  const GlassRim({required this.radius, this.dark = false, this.strength = 1});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.6);
    if (rect.isEmpty) return;
    Color c(int argb) {
      final color = Color(argb);
      return color.withValues(alpha: color.a * strength * (dark ? 0.55 : 1));
    }

    canvas.drawRSuperellipse(
      RSuperellipse.fromRectAndRadius(rect, Radius.circular(min(radius, rect.shortestSide / 2))),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c(0xF2FFFFFF), c(0x66FFFFFF), c(0x2EFFFFFF), c(0x5CBFEFFF), c(0x8CFFD3F0), c(0xD9FFFFFF)],
          stops: const [0, 0.22, 0.5, 0.72, 0.86, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(GlassRim old) => old.radius != radius || old.dark != dark || old.strength != strength;
}

/// A frosted pane set into a lit card. The light behind it is already soft, so
/// it needs no blur of its own.
class GlassPlate extends StatelessWidget {
  final double radius;
  final EdgeInsetsGeometry padding;
  final double frost;
  final Widget child;

  const GlassPlate({
    super.key,
    required this.radius,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.frost = 0.42,
  });

  @override
  Widget build(BuildContext context) => CustomPaint(
        foregroundPainter: GlassRim(radius: radius),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(radius)),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: min(1, frost * 1.3)),
                Colors.white.withValues(alpha: frost * 0.75),
              ],
            ),
          ),
          child: Padding(padding: padding, child: child),
        ),
      );
}

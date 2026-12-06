import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Turns mushaf pages like paper. The book reads right to left, so dragging to
/// the right lifts the left edge of the leaf and folds it over to the next page,
/// and dragging to the left brings the previous page back.
class PageTurner extends StatefulWidget {
  /// The page showing (the first of the two in a spread).
  final int page;

  /// Pages per turn: 2 for a spread.
  final int step;
  final int lastPage;
  final Widget Function(int page) builder;
  final ValueChanged<int> onTurned;

  /// Fills each leaf so the one underneath never shows through.
  final Color background;

  /// The colour of the back of a leaf.
  final Color paper;

  /// False while a finger is doing something else on the page.
  final bool Function()? canDrag;

  const PageTurner({
    super.key,
    required this.page,
    this.step = 1,
    this.lastPage = 604,
    required this.builder,
    required this.onTurned,
    required this.background,
    required this.paper,
    this.canDrag,
  });

  @override
  State<PageTurner> createState() => _PageTurnerState();
}

class _PageTurnerState extends State<PageTurner> with SingleTickerProviderStateMixin {
  /// How much of the upper leaf is folded over: 0 flat, 1 fully turned.
  late final AnimationController _fold;
  static const _full = Duration(milliseconds: 520);

  /// The lower-numbered page of the turn in progress. Null when at rest.
  int? _leaf;
  bool _forward = true;
  bool _dragging = false;
  double _dragged = 0;

  /// Where up the page the finger took hold, from -0.5 (top) to 0.5.
  double _grip = 0.25;
  int _turn = 0;

  @override
  void initState() {
    super.initState();
    // Not on first use: leaving before any turn would then create it while the
    // widget is being torn down, which throws.
    _fold = AnimationController(vsync: this, duration: _full);
  }

  @override
  void didUpdateWidget(covariant PageTurner old) {
    super.didUpdateWidget(old);
    if (old.page == widget.page) return;
    final turnedByHand = _leaf != null &&
        widget.page == (_forward ? _leaf! + widget.step : _leaf!);
    if (turnedByHand) {
      _rest();
    } else if ((widget.page - old.page).abs() == widget.step && old.step == widget.step) {
      // The next or previous page was asked for elsewhere (audio, keyboard).
      _forward = widget.page > old.page;
      _leaf = math.min(old.page, widget.page);
      _grip = 0.25;
      _fold.value = _forward ? 0 : 1;
      _run(_forward ? 1 : 0).then((done) {
        if (done && mounted) setState(_rest);
      });
    } else {
      _rest();
    }
  }

  void _rest() {
    _turn++;
    _leaf = null;
    _dragging = false;
    _fold.stop();
    _fold.value = 0;
  }

  /// Animates to [target]; false if another turn took over on the way.
  Future<bool> _run(double target) async {
    final turn = ++_turn;
    final distance = (target - _fold.value).abs();
    await _fold
        .animateTo(target, duration: _full * math.max(distance, 0.35), curve: Curves.easeInOut)
        .orCancel
        .catchError((_) {});
    return turn == _turn;
  }

  void _start(DragStartDetails details, double height) {
    if (widget.canDrag?.call() == false) return;
    _turn++;
    _fold.stop();
    _dragging = true;
    _dragged = 0;
    _leaf = null;
    _grip = (details.localPosition.dy / height - 0.5).clamp(-0.5, 0.5);
  }

  void _update(DragUpdateDetails details, double width) {
    if (!_dragging) return;
    _dragged += details.delta.dx;
    if (_leaf == null) {
      if (_dragged == 0) return;
      final forward = _dragged > 0;
      final next = widget.page + (forward ? widget.step : -widget.step);
      if (next < 1 || next > widget.lastPage) {
        _dragged = 0;
        return;
      }
      setState(() {
        _forward = forward;
        _leaf = math.min(widget.page, next);
      });
    }
    final progress = ((_forward ? _dragged : -_dragged) / width).clamp(0.0, 1.0);
    _fold.value = _forward ? progress : 1 - progress;
  }

  Future<void> _end(DragEndDetails details) async {
    if (!_dragging) return;
    _dragging = false;
    final leaf = _leaf;
    if (leaf == null) return;
    final progress = _forward ? _fold.value : 1 - _fold.value;
    final fling = (details.primaryVelocity ?? 0) * (_forward ? 1 : -1);
    final commit = fling > 320 || (fling > -320 && progress > 0.3);
    final target = (_forward == commit) ? 1.0 : 0.0;
    if (!await _run(target) || !mounted) return;
    if (commit) {
      HapticFeedback.lightImpact();
      widget.onTurned(_forward ? leaf + widget.step : leaf);
    } else {
      setState(_rest);
    }
  }

  void _cancel() {
    if (!_dragging) return;
    _dragging = false;
    setState(_rest);
  }

  @override
  void dispose() {
    _fold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final leaf = _leaf;
    final top = leaf ?? widget.page;
    final under = leaf == null ? null : leaf + widget.step;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;

        // The same wrapping for both leaves, so a page keeps its state when it
        // moves from underneath to on top.
        Widget sheet(int page, Animation<double>? fold) => Positioned.fill(
              key: ValueKey(page),
              child: ClipPath(
                clipper: _FlatPart(fold, _grip),
                child: ColoredBox(color: widget.background, child: widget.builder(page)),
              ),
            );

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragStart: (d) => _start(d, size.height),
          onHorizontalDragUpdate: (d) => _update(d, size.width),
          onHorizontalDragEnd: _end,
          onHorizontalDragCancel: _cancel,
          child: ClipRect(
            child: Stack(
              children: [
                if (under != null) sheet(under, null),
                sheet(top, leaf == null ? null : _fold),
                if (leaf != null)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(painter: _FoldPainter(_fold, _grip, widget.paper)),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Where the crease runs for a given fold: slightly slanted, like a page lifted
/// by one corner, and upright again at both ends of the turn.
({double top, double bottom}) _crease(double fold, double grip, Size size) {
  final x = fold * size.width;
  final tilt = size.width * 0.22 * grip * math.sin(math.pi * fold);
  return (top: x - tilt, bottom: x + tilt);
}

/// The part of a leaf that still lies flat: to the right of the crease.
class _FlatPart extends CustomClipper<Path> {
  final Animation<double>? fold;
  final double grip;

  _FlatPart(this.fold, this.grip) : super(reclip: fold);

  @override
  Path getClip(Size size) {
    final value = fold?.value ?? 0;
    if (value <= 0) return Path()..addRect(Offset.zero & size);
    final crease = _crease(value, grip, size);
    return Path()
      ..moveTo(crease.top, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(crease.bottom, size.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant _FlatPart old) => old.fold != fold || old.grip != grip;
}

/// The folded-over back of the leaf and the shadows it casts.
class _FoldPainter extends CustomPainter {
  final Animation<double> fold;
  final double grip;
  final Color paper;

  _FoldPainter(this.fold, this.grip, this.paper) : super(repaint: fold);

  @override
  void paint(Canvas canvas, Size size) {
    final value = fold.value;
    if (value <= 0 || value >= 1) return;
    final crease = _crease(value, grip, size);
    final a = Offset(crease.top, 0);
    final b = Offset(crease.bottom, size.height);
    final along = (b - a) / (b - a).distance;
    // Mirrors a point of the lifted part across the crease.
    Offset mirror(Offset p) {
      final d = p - a;
      final onLine = a + along * (d.dx * along.dx + d.dy * along.dy);
      return onLine * 2 - p;
    }

    final middle = (a + b) / 2;
    // Away from the crease, toward the revealed page.
    final left = Offset(-along.dy, along.dx);
    final shade = math.sin(math.pi * value).clamp(0.0, 1.0);

    // 1. The shadow the raised leaf throws on the page being revealed.
    final revealed = Path()
      ..moveTo(0, 0)
      ..lineTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      revealed,
      Paint()
        ..shader = LinearGradient(
          colors: [Colors.black.withValues(alpha: 0.38 * shade + 0.07), Colors.transparent],
        ).createShader(Rect.fromPoints(middle, middle + left * 54)),
    );

    // 2. The back of the leaf, its outer edge bowing a little.
    final topCorner = mirror(Offset.zero);
    final bottomCorner = mirror(Offset(0, size.height));
    final bow = Offset(18 * shade, 0);
    final edge = (topCorner + bottomCorner) / 2 + bow;
    final back = Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(topCorner.dx, topCorner.dy)
      ..quadraticBezierTo(edge.dx, edge.dy, bottomCorner.dx, bottomCorner.dy)
      ..lineTo(b.dx, b.dy)
      ..close();

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawPath(
      back,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.30)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    canvas.drawPath(back, Paint()..color = paper);
    final width = (edge - middle).distance.clamp(1.0, size.width);
    canvas.drawPath(
      back,
      Paint()
        ..shader = LinearGradient(
          // Dark in the crease, a highlight where the paper rounds over.
          colors: [
            Colors.black.withValues(alpha: 0.24),
            Colors.white.withValues(alpha: 0.12),
            Colors.transparent,
            Colors.black.withValues(alpha: 0.10),
          ],
          stops: const [0.0, 0.16, 0.6, 1.0],
        ).createShader(Rect.fromPoints(middle, middle - left * width)),
    );
    canvas.drawPath(
      back,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = Colors.black.withValues(alpha: 0.18),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FoldPainter old) =>
      old.fold != fold || old.grip != grip || old.paper != paper;
}

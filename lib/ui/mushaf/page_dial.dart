import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/models/quran_types.dart';
import '../../core/theme/app_theme.dart';
import '../common/aura.dart';
import '../common/light.dart';

/// The colour of the mushaf's ribbon.
const ribbonColour = Color(0xFFC21D4B);

/// A scale of all the pages that runs under a still pointer, a longer mark
/// where each juz begins. It goes the way the book does: drawn to the right, it
/// goes forward.
class PageDial extends StatefulWidget {
  final AppColors colors;
  final Aura aura;
  final int page;
  final int? ribbon;
  final int lastPage;

  /// The page under the pointer while it moves, then null.
  final ValueChanged<int?> onPeek;
  final ValueChanged<int> onPage;

  const PageDial({
    super.key,
    required this.colors,
    required this.aura,
    required this.page,
    required this.ribbon,
    required this.onPeek,
    required this.onPage,
    this.lastPage = 604,
  });

  @override
  State<PageDial> createState() => _PageDialState();
}

class _PageDialState extends State<PageDial> {
  static const _step = 8.0;

  late final _scroll = ScrollController(initialScrollOffset: _offsetOf(widget.page), keepScrollOffset: false);

  /// Set while a finger turns it, until it comes to rest.
  bool _held = false;
  int? _under;

  double _offsetOf(int page) => (page - 1) * _step;

  @override
  void didUpdateWidget(PageDial old) {
    super.didUpdateWidget(old);
    if (old.page == widget.page || _held) return;
    // After this frame: the scale can't be moved while it is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) => _rest());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Brings the open page under the pointer.
  void _rest() {
    if (!mounted || !_scroll.hasClients) return;
    final to = _offsetOf(widget.page);
    if ((to - _scroll.offset).abs() < 0.5) return;
    if (Ambient.moves(context) && (to - _scroll.offset).abs() < _step * 40) {
      _scroll.animateTo(to, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
    } else {
      _scroll.jumpTo(to);
    }
  }

  bool _onScroll(ScrollNotification n) {
    if (n is ScrollStartNotification && n.dragDetails != null) _held = true;
    if (!_held) return true;
    final page = (n.metrics.pixels / _step).round().clamp(0, widget.lastPage - 1) + 1;
    if (n is ScrollUpdateNotification && page != _under) {
      if (_under != null) HapticFeedback.selectionClick();
      _under = page;
      widget.onPeek(page);
    }
    if (n is ScrollEndNotification) {
      _held = false;
      _under = null;
      scheduleMicrotask(() {
        if (!mounted) return;
        widget.onPeek(null);
        if (page != widget.page) widget.onPage(page);
        WidgetsBinding.instance.addPostFrameCallback((_) => _rest());
        WidgetsBinding.instance.scheduleFrame();
      });
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.page, last = widget.lastPage;
    return Semantics(
      container: true,
      slider: true,
      label: 'Page',
      value: '$page of $last',
      increasedValue: '${(page + 1).clamp(1, last)} of $last',
      decreasedValue: '${(page - 1).clamp(1, last)} of $last',
      onIncrease: () => widget.onPage((page + 1).clamp(1, last)),
      onDecrease: () => widget.onPage((page - 1).clamp(1, last)),
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) => Stack(
            children: [
              ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (area) => const LinearGradient(
                  colors: [Color(0x00000000), Color(0xFF000000), Color(0xFF000000), Color(0x00000000)],
                  stops: [0, 0.3, 0.7, 1],
                ).createShader(area),
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onScroll,
                  child: SingleChildScrollView(
                    controller: _scroll,
                    scrollDirection: Axis.horizontal,
                    reverse: true,
                    physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: Size(box.maxWidth + (last - 1) * _step, box.maxHeight),
                        painter: _ScalePainter(
                          line: widget.colors.foreground,
                          juz: widget.aura.mid,
                          ribbon: widget.ribbon,
                          last: last,
                          half: box.maxWidth / 2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(child: CustomPaint(painter: _PointerPainter(widget.colors.foreground))),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScalePainter extends CustomPainter {
  final Color line;
  final Color juz;
  final int? ribbon;
  final int last;
  final double half;

  const _ScalePainter({
    required this.line,
    required this.juz,
    required this.ribbon,
    required this.last,
    required this.half,
  });

  static final _starts = {for (final j in JUZ_DATA) j.startPage};

  @override
  void paint(Canvas canvas, Size size) {
    final foot = size.height - 9;
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (var page = 1; page <= last; page++) {
      final x = size.width - half - (page - 1) * _PageDialState._step;
      final start = _starts.contains(page);
      canvas.drawLine(
        Offset(x, foot),
        Offset(
            x,
            foot -
                (start
                    ? 20
                    : page % 10 == 0
                        ? 14
                        : 9)),
        paint
          ..strokeWidth = start ? 2.4 : 1.4
          ..color = start ? juz : line.withValues(alpha: page % 10 == 0 ? 0.6 : 0.36),
      );
      if (page == ribbon) {
        canvas.drawPath(
          Path()
            ..moveTo(x - 4, 4)
            ..lineTo(x + 4, 4)
            ..lineTo(x + 4, 19)
            ..lineTo(x, 15)
            ..lineTo(x - 4, 19)
            ..close(),
          Paint()..color = ribbonColour,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_ScalePainter old) =>
      old.line != line || old.juz != juz || old.ribbon != ribbon || old.last != last || old.half != half;
}

class _PointerPainter extends CustomPainter {
  final Color color;
  const _PointerPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2, foot = size.height - 9;
    canvas.drawLine(
      Offset(x, foot),
      Offset(x, foot - 24),
      Paint()
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
    canvas.drawPath(
      Path()
        ..moveTo(x, foot - 21)
        ..lineTo(x - 5.5, foot - 29)
        ..lineTo(x + 5.5, foot - 29)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_PointerPainter old) => old.color != color;
}

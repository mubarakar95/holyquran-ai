import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../common/aura.dart';

/// The paper of the mushaf.
Color paperOf(AppThemeMode mode) => switch (mode) {
      AppThemeMode.light => Colors.white,
      AppThemeMode.creme => const Color(0xFFF7F2E9),
      AppThemeMode.dark => const Color(0xFF121016),
    };

/// The back of a leaf as it turns.
Color paperBackOf(AppThemeMode mode) => switch (mode) {
      AppThemeMode.light => const Color(0xFFF6F2EE),
      AppThemeMode.creme => const Color(0xFFEFE5CC),
      AppThemeMode.dark => const Color(0xFF221E28),
    };

/// The corners of a leaf: round on the outside, nearly square at the spine. Odd
/// pages are the right-hand page, so their spine is on the left.
BorderRadius leafCorners(int page) {
  const outer = Radius.circular(16), spine = Radius.circular(5);
  return page.isOdd
      ? const BorderRadius.horizontal(left: spine, right: outer)
      : const BorderRadius.horizontal(left: outer, right: spine);
}

/// One leaf of the mushaf: paper, and the shade where it dips into the spine.
class BookPage extends StatelessWidget {
  final int pageNumber;
  final AppThemeMode themeMode;
  final Widget child;

  const BookPage({
    super.key,
    required this.pageNumber,
    required this.themeMode,
    required this.child,
  });

  static const padding = EdgeInsets.fromLTRB(5, 7, 5, 4);

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: leafCorners(pageNumber),
        child: CustomPaint(
          painter: _LeafPainter(themeMode: themeMode, rightHand: pageNumber.isOdd),
          child: Padding(padding: padding, child: child),
        ),
      );
}

class _LeafPainter extends CustomPainter {
  final AppThemeMode themeMode;
  final bool rightHand;

  const _LeafPainter({required this.themeMode, required this.rightHand});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = paperOf(themeMode));
    final spine = Rect.fromLTWH(rightHand ? 0 : size.width - 30, 0, 30, size.height);
    canvas.drawRect(
      spine,
      Paint()
        ..shader = LinearGradient(
          begin: rightHand ? Alignment.centerLeft : Alignment.centerRight,
          end: rightHand ? Alignment.centerRight : Alignment.centerLeft,
          colors: themeMode == AppThemeMode.dark
              ? const [Color(0x99000000), Color(0x14FFFFFF), Color(0x00FFFFFF)]
              : const [Color(0x2E2A1420), Color(0x0A2A1420), Color(0x00000000)],
          stops: const [0, 0.42, 1],
        ).createShader(spine),
    );
  }

  @override
  bool shouldRepaint(_LeafPainter old) => old.themeMode != themeMode || old.rightHand != rightHand;
}

/// The book the open page lies on: the leaves under it, more of them the
/// further you are, and the light it throws around itself.
class BookBody extends StatelessWidget {
  final int page;

  /// Whether both pages of a spread are open.
  final bool spread;
  final AppThemeMode themeMode;
  final Aura aura;
  final Widget child;

  const BookBody({
    super.key,
    required this.page,
    required this.themeMode,
    required this.aura,
    required this.child,
    this.spread = false,
  });

  /// Room at each side for the leaves underneath.
  static const double side = 9;
  static const double foot = 4;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _BodyPainter(page: page, spread: spread, themeMode: themeMode, aura: aura),
        child: Padding(padding: const EdgeInsets.fromLTRB(side, 0, side, foot), child: child),
      );
}

class _BodyPainter extends CustomPainter {
  final int page;
  final bool spread;
  final AppThemeMode themeMode;
  final Aura aura;

  const _BodyPainter({required this.page, required this.spread, required this.themeMode, required this.aura});

  @override
  void paint(Canvas canvas, Size size) {
    final dark = themeMode == AppThemeMode.dark;
    final leaf = Rect.fromLTRB(BookBody.side, 0, size.width - BookBody.side, size.height - BookBody.foot);
    // The pages already read lie on the right, those to come on the left.
    final read = page / 604;
    final right = spread || page.isOdd ? 2 + (BookBody.side - 4) * read : 0.0;
    final left = spread || page.isEven ? 2 + (BookBody.side - 4) * (1 - read) : 0.0;
    final corners = leafCorners(page);
    RRect under(double t) => RRect.fromRectAndCorners(
          Rect.fromLTRB(
            leaf.left - left * t,
            leaf.top + 1.5 * t,
            leaf.right + right * t,
            leaf.bottom + BookBody.foot * t,
          ),
          topLeft: spread ? corners.topRight : corners.topLeft,
          bottomLeft: spread ? corners.topRight : corners.bottomLeft,
          topRight: corners.topRight,
          bottomRight: corners.bottomRight,
        );

    // Its own light first, then its weight.
    final body = under(1);
    canvas.drawRRect(
      body.inflate(3),
      Paint()
        ..color = aura.mid.withValues(alpha: dark ? 0.42 : 0.34)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20),
    );
    canvas.drawRRect(
      body.shift(const Offset(0, 7)),
      Paint()
        ..color = Color.lerp(aura.core, Colors.black, 0.3)!.withValues(alpha: dark ? 0.7 : 0.26)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    final paper = paperOf(themeMode);
    final edge = dark ? const Color(0xFF3A3442) : const Color(0xFFD9CCC6);
    final sheets = max(2, (max(left, right) / 1.5).round());
    for (var i = sheets; i > 0; i--) {
      final at = under(i / sheets);
      canvas.drawRRect(at, Paint()..color = Color.lerp(paper, edge, 0.35)!);
      canvas.drawRRect(
        at,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6
          ..color = edge,
      );
    }
  }

  @override
  bool shouldRepaint(_BodyPainter old) =>
      old.page != page || old.spread != spread || old.themeMode != themeMode || old.aura != aura;
}

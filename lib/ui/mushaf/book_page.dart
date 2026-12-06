import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Sets a mushaf page into an open book: paper, the stacked page edges on the
/// outer side and the shading of the fold. Odd pages are the right-hand page,
/// so their fold is on the left.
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

  static const double _edge = 10;

  @override
  Widget build(BuildContext context) {
    final rightHand = pageNumber.isOdd;
    return CustomPaint(
      painter: _BookPainter(themeMode: themeMode, rightHand: rightHand),
      child: Padding(
        padding: EdgeInsets.fromLTRB(rightHand ? 4 : _edge, 6, rightHand ? _edge : 4, 6),
        child: child,
      ),
    );
  }
}

class _BookPainter extends CustomPainter {
  final AppThemeMode themeMode;
  final bool rightHand;

  const _BookPainter({required this.themeMode, required this.rightHand});

  @override
  void paint(Canvas canvas, Size size) {
    final colors = AppColors.fromMode(themeMode);
    final paper = switch (themeMode) {
      AppThemeMode.light => Colors.white,
      AppThemeMode.creme => colors.background,
      AppThemeMode.dark => const Color(0xFF0E0E11),
    };

    // Draw as a right-hand page, mirrored for a left-hand one.
    canvas.save();
    if (!rightHand) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }

    const corner = Radius.circular(14);
    RRect leaf(double inset) => RRect.fromRectAndCorners(
          Rect.fromLTRB(0, inset, size.width - inset, size.height - inset),
          topRight: corner,
          bottomRight: corner,
        );

    canvas.drawRRect(
      leaf(2),
      Paint()
        ..color = Colors.black.withValues(alpha: colors.isDark ? 0.5 : 0.12)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    // The pages underneath, then the open one.
    for (final inset in const [1.0, 3.5]) {
      canvas.drawRRect(leaf(inset), Paint()..color = paper);
      canvas.drawRRect(
        leaf(inset),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7
          ..color = colors.border,
      );
    }
    canvas.drawRRect(leaf(6), Paint()..color = paper);
    canvas.drawRRect(
      leaf(6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = colors.border,
    );

    final fold = Rect.fromLTWH(0, 6, 26, size.height - 12);
    canvas.drawRect(
      fold,
      Paint()
        ..shader = LinearGradient(
          colors: [
            colors.isDark
                ? Colors.white.withValues(alpha: 0.07)
                : Colors.black.withValues(alpha: 0.13),
            Colors.transparent,
          ],
        ).createShader(fold),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BookPainter old) =>
      old.themeMode != themeMode || old.rightHand != rightHand;
}

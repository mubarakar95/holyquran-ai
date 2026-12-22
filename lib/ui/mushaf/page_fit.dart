import 'dart:math';
import 'dart:ui';

import '../../core/models/qvp_models.dart';

/// Where a page's writing goes in the space it is given.
///
/// Every page is set at the same size, as printed. The two opening pages hold a
/// few short lines in the middle of a wide page, which are small on a phone, so
/// those are brought closer. The band with the surah's name keeps its size.
class PageFit {
  /// The writing.
  final double scale;
  final double x;
  final double y;

  /// The surah's band.
  final double bandScale;
  final double bandX;
  final double bandY;

  const PageFit._(this.scale, this.x, this.y, this.bandScale, this.bandX, this.bandY);

  /// Whether the band is placed apart from the writing.
  bool get closer => scale != bandScale || y != bandY;

  static const _surahName = 1;

  factory PageFit.of(QvpDecodedPage page, Size space) {
    // Snug inside the inner rules of the frame.
    const gapX = 0.5, gapY = 0.8;
    final base = min(space.width / (page.width + 2 * gapX), space.height / (page.height + 2 * gapY));
    final left = (space.width - page.width * base) / 2;
    final top = (space.height - page.height * base) / 2;
    if (page.pageNumber > 2) {
      // Centred by its ink, so both sides have the same margin.
      final shift = page.lines.length >= 12 ? (page.width / 2 - page.inkCenterX).clamp(-3.0, 3.0) : 0.0;
      final x = left + shift * base;
      return PageFit._(base, x, top, base, x, top);
    }

    final band = <int>{};
    var over = double.infinity, under = 0.0;
    for (final d in page.decorations) {
      if (d.decoration != _surahName) continue;
      for (var i = d.firstPath; i < d.firstPath + d.nPaths; i++) {
        band.add(i);
        over = min(over, page.paths[i].box[1]);
        under = max(under, page.paths[i].box[3]);
      }
    }
    var ink = Rect.fromLTRB(double.infinity, double.infinity, double.negativeInfinity, double.negativeInfinity);
    for (final (i, path) in page.paths.indexed) {
      if (band.contains(i)) continue;
      final [x0, y0, x1, y1] = path.box;
      ink = Rect.fromLTRB(min(ink.left, x0), min(ink.top, y0), max(ink.right, x1), max(ink.bottom, y1));
    }
    if (!ink.isFinite || ink.isEmpty || band.isEmpty) return PageFit._(base, left, top, base, left, top);
    // The band and the writing stand together in the middle of the page.
    const between = 14.0, edge = 12.0;
    final tall = under - over;
    final near = min(
      page.width * 0.92 / ink.width,
      (page.height - 2 * edge - tall - between) / ink.height,
    ).clamp(1.0, 1.5);
    final scale = base * near;
    final from = (page.height - tall - between - ink.height * near) / 2;
    return PageFit._(
      scale,
      left + page.width / 2 * base - ink.center.dx * scale,
      top + (from + tall + between) * base - ink.top * scale,
      base,
      left,
      top + (from - over) * base,
    );
  }
}

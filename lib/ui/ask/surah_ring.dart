import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/services/offline_audio_service.dart' show SURAH_AYAH_COUNTS;
import '../common/aura.dart';
import '../common/light.dart';

/// The whole Quran as a ring: a tick for each surah, as long as the surah is,
/// from Al-Fatihah at the top and round to the left as it is written.
///
/// Light runs round it while it is searched. Then the surahs in [cited] stand
/// out.
class SurahRing extends StatelessWidget {
  final double size;
  final bool searching;
  final Set<int> cited;
  final Widget? child;

  const SurahRing({super.key, required this.size, this.searching = false, this.cited = const {}, this.child});

  @override
  Widget build(BuildContext context) {
    final moves = Ambient.moves(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: cited.isEmpty ? 0 : 1),
      duration: Duration(milliseconds: moves ? 1200 : 0),
      curve: Curves.easeOutBack,
      builder: (context, found, child) => TweenAnimationBuilder<double>(
        tween: Tween(end: searching ? 1 : 0),
        duration: Duration(milliseconds: moves ? 500 : 0),
        builder: (context, search, child) => CustomPaint(
          painter: _RingPainter(cited, found, search, Ambient.of(context)),
          child: child,
        ),
        child: child,
      ),
      child: SizedBox.square(dimension: size, child: Center(child: child)),
    );
  }
}

class _RingPainter extends CustomPainter {
  final Set<int> cited;
  final double found;
  final double search;

  _RingPainter(this.cited, this.found, this.search, Listenable? clock) : super(repaint: clock);

  /// From 0 for the shortest surah to 1 for the longest.
  static final _long = [for (final ayahs in SURAH_AYAH_COUNTS) log(ayahs / 3) / log(286 / 3)];

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final outer = size.shortestSide / 2;
    final inner = outer * 0.68;
    final reach = outer * 0.93 - inner;
    final t = Ambient.instance.time;
    final paint = Paint()..strokeCap = StrokeCap.round;
    final width = size.shortestSide / 150;
    for (var i = 0; i < 114; i++) {
      final share = i / 114;
      final way = Offset.fromDirection(-pi / 2 - share * 2 * pi);
      // Slow and soft at rest. In a search, quick with a tail behind it.
      final drift = pow(0.5 + 0.5 * cos((share - t * 0.05) * 2 * pi), 10).toDouble();
      final behind = (t * 0.55 - share) % 1;
      final glint = drift * 0.5 * (1 - search) + exp(-behind * 7) * search;
      final here = cited.contains(i + 1) ? found : 0.0;
      final from = centre + way * (inner - outer * 0.04 * here);
      final to = centre +
          way * (inner + reach * (0.16 + 0.84 * _long[i]) * (1 + 0.12 * glint) + (outer - inner - reach) * here);
      final faint = 0.5 - 0.22 * min(1, max(0, found));
      canvas.drawLine(
        from,
        to,
        paint
          ..strokeWidth = width * (1 + 0.7 * glint + 1.4 * here)
          ..color = Color.lerp(
            Color.lerp(Colors.white, Aura.needle, search * glint)!.withValues(alpha: min(1, faint + 0.5 * glint)),
            Aura.needle,
            here.clamp(0, 1),
          )!,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.cited != cited || old.found != found || old.search != search;
}

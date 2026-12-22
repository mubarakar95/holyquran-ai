import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../explore/ayah_card.dart';

/// How light falls on the writing of a mushaf page: always behind it, so the
/// ink keeps its black.
class PageLight {
  /// Behind an ayah that is pointed out.
  final Color ayah;

  /// Behind one word, from its top left to its bottom right.
  final List<Color> word;
  final Color rim;
  final Color halo;

  /// Ink of the words already recited.
  final Color heard;

  const PageLight._({
    required this.ayah,
    required this.word,
    required this.rim,
    required this.halo,
    required this.heard,
  });

  factory PageLight.of(int surah, AppColors colors) {
    final aura = auraOfSurah(surah);
    return colors.isDark
        ? PageLight._(
            ayah: aura.mid.withValues(alpha: 0.24),
            word: [aura.mid.withValues(alpha: 0.72), aura.mid.withValues(alpha: 0.5)],
            rim: aura.glow.withValues(alpha: 0.7),
            halo: aura.mid.withValues(alpha: 0.55),
            heard: aura.edge,
          )
        : PageLight._(
            ayah: aura.edge.withValues(alpha: 0.34),
            word: [aura.glow.withValues(alpha: 0.85), aura.edge],
            rim: aura.mid.withValues(alpha: 0.55),
            halo: aura.mid.withValues(alpha: 0.35),
            heard: Color.lerp(aura.mid, aura.core, 0.28)!,
          );
  }
}

import 'package:flutter/material.dart';

import '../../core/journey/training.dart';
import '../common/aura.dart';
import '../common/qalam.dart';

/// How each strand of hifz is named and marked, everywhere it appears.
extension TrackLook on Track {
  String get title => switch (this) { Track.fresh => 'New', Track.recent => 'Recent', Track.older => 'Older' };

  /// What a hifz teacher calls it.
  String get term => switch (this) { Track.fresh => 'Sabaq', Track.recent => 'Sabqi', Track.older => 'Manzil' };

  IconData get icon => switch (this) {
        Track.fresh => Qalam.add,
        Track.recent => Qalam.replay,
        Track.older => Qalam.layers,
      };

  Aura get aura => switch (this) {
        Track.fresh => Aura.orchid,
        Track.recent => Aura.clay,
        Track.older => Aura.sage,
      };
}

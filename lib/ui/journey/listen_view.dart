import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/journey/exercises.dart';
import '../../core/services/offline_audio_service.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/audio_player_provider.dart';
import '../../providers/service_providers.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';

/// Translations for one surah in the reader's language, empty when offline.
final _surahTranslationProvider = FutureProvider.autoDispose.family<Map<String, String>, int>((ref, surah) async {
  final language = ref.watch(settingsProvider.select((s) => s.language));
  try {
    return await ref.watch(meaningsServiceProvider).translation(language, surah);
  } catch (_) {
    return const {};
  }
});

/// The ayahs of a lesson read by the chosen reciter, one after another, each
/// as many times as asked. Tapping an ayah starts from it.
class ListenView extends ConsumerStatefulWidget {
  final AppColors colors;
  final List<AyahWords> ayahs;

  const ListenView({super.key, required this.colors, required this.ayahs});

  @override
  ConsumerState<ListenView> createState() => _ListenViewState();
}

class _ListenViewState extends ConsumerState<ListenView> {
  final AudioPlayer _player = AudioPlayer();
  int _times = 3;

  /// The ayah being read, and which time through it is.
  int? _index;
  int _round = 1;
  bool _failed = false;

  /// Changes whenever playing starts or stops, so an older run ends itself.
  int _run = 0;

  @override
  void dispose() {
    _run++;
    _player.dispose();
    super.dispose();
  }

  Future<void> _play(int from) async {
    final run = ++_run;
    await _player.stop();
    final reciter = ref.read(audioPlayerProvider).reciter;
    final offline = ref.read(offlineAudioServiceProvider);
    try {
      for (var i = from; i < widget.ayahs.length; i++) {
        final ayah = widget.ayahs[i];
        final kept = await offline.getLocalAudioPathIfExists(reciter.id, ayah.surah, ayah.ayah);
        if (run != _run) return;
        if (kept != null) {
          await _player.setFilePath(kept);
        } else {
          await _player.setUrl(getRemoteAudioUrl(reciter, ayah.surah, ayah.ayah));
        }
        for (var round = 1; round <= _times; round++) {
          if (run != _run) return;
          setState(() {
            _index = i;
            _round = round;
            _failed = false;
          });
          await _player.seek(Duration.zero);
          await _player.play(); // Ends when the ayah does.
          if (run != _run) return;
          await _player.pause();
        }
      }
      if (run == _run) setState(() => _index = null);
    } catch (_) {
      if (run == _run && mounted) {
        setState(() {
          _index = null;
          _failed = true;
        });
      }
    }
  }

  void _stop() {
    _run++;
    unawaited(_player.stop());
    setState(() => _index = null);
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final language = ref.watch(settingsProvider.select((s) => s.language));
    final meanings = ref.watch(_surahTranslationProvider(widget.ayahs.first.surah)).valueOrNull ?? const {};
    final playing = _index != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: PillSegments<int>(
                colors: colors,
                options: const {1: 'Once', 3: '3 times', 5: '5 times'},
                selected: _times,
                onSelected: (n) => setState(() => _times = n),
              ),
            ),
            const SizedBox(width: AppSpace.gap),
            FilledButton.icon(
              onPressed: playing ? _stop : () => _play(0),
              icon: Icon(playing ? Icons.stop_rounded : Icons.play_arrow_rounded),
              label: Text(playing ? 'Stop' : 'Play'),
            ),
          ],
        ),
        if (_failed)
          const Padding(
            padding: EdgeInsets.only(top: AppSpace.gap),
            child: Text(
              'The recitation could not be played. Check your connection.',
              style: TextStyle(fontSize: 14, color: Colors.redAccent),
            ),
          ),
        const SizedBox(height: AppSpace.pad),
        for (var i = 0; i < widget.ayahs.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.gap),
            child: _AyahCard(
              colors: colors,
              ayah: widget.ayahs[i],
              meaning: meanings[widget.ayahs[i].verseKey],
              rightToLeft: language.rightToLeft,
              round: _index == i ? '$_round of $_times' : null,
              onTap: () => _play(i),
            ),
          ),
      ],
    );
  }
}

class _AyahCard extends StatelessWidget {
  final AppColors colors;
  final AyahWords ayah;
  final String? meaning;
  final bool rightToLeft;

  /// How far through the repeats it is, while it is being read.
  final String? round;
  final VoidCallback onTap;

  const _AyahCard({
    required this.colors,
    required this.ayah,
    required this.meaning,
    required this.rightToLeft,
    required this.round,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final active = round != null;
    return AppCard(
      colors: colors,
      color: active ? Color.alphaBlend(colors.accent.withValues(alpha: 0.12), colors.surface) : null,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                active ? Icons.volume_up_rounded : Icons.play_circle_fill_rounded,
                size: 20,
                color: colors.accent,
              ),
              const SizedBox(width: 6),
              Text(
                'Ayah ${ayah.ayah}${active ? ', $round' : ''}',
                style: AppText.eyebrow(active ? colors.accent : colors.muted).copyWith(fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            ayah.arabic.join(' '),
            textDirection: TextDirection.rtl,
            style: TextStyle(fontFamily: 'Amiri', fontSize: 26, height: 1.9, color: colors.foreground),
          ),
          if (meaning != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                meaning!,
                textDirection: rightToLeft ? TextDirection.rtl : TextDirection.ltr,
                style: TextStyle(fontSize: 14, height: 1.4, color: colors.muted),
              ),
            ),
        ],
      ),
    );
  }
}

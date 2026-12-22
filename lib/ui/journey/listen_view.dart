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
import '../../providers/surah_provider.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../common/qalam.dart';

/// The ayahs of a lesson read by the chosen reciter, one after another, each
/// as many times as asked. Tapping an ayah starts from it.
class ListenView extends ConsumerStatefulWidget {
  final AppColors colors;
  final Aura aura;
  final List<AyahWords> ayahs;

  const ListenView({super.key, required this.colors, required this.aura, required this.ayahs});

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
        final open = await openRecording(
          () => kept != null
              ? _player.setFilePath(kept)
              : _player.setUrl(getRemoteAudioUrl(reciter, ayah.surah, ayah.ayah)),
          reset: _player.stop,
          wanted: () => run == _run,
        );
        if (!open) return;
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
    final meanings = ref.watch(surahTranslationProvider(widget.ayahs.first.surah)).valueOrNull ?? const {};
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
              icon: Icon(playing ? Qalam.stop : Qalam.play),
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
              aura: widget.aura,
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
  final Aura aura;
  final AyahWords ayah;
  final String? meaning;
  final bool rightToLeft;

  /// How far through the repeats it is, while it is being read.
  final String? round;
  final VoidCallback onTap;

  const _AyahCard({
    required this.colors,
    required this.aura,
    required this.ayah,
    required this.meaning,
    required this.rightToLeft,
    required this.round,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final active = round != null;
    final ink = active ? Aura.ink : colors.foreground;
    final faint = active ? Aura.ink : colors.muted;
    return AppCard(
      colors: colors,
      color: active ? aura.edge : null,
      padding: const EdgeInsets.fromLTRB(12, 12, 18, 14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(shape: BoxShape.circle, color: active ? aura.dusk : aura.edge),
                child: Icon(
                  active ? Qalam.sound : Qalam.play,
                  size: 19,
                  color: active ? Colors.white : Aura.ink,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Ayah ${ayah.ayah}${active ? ', $round' : ''}',
                style: AppText.eyebrow(faint).copyWith(fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            ayah.arabic.join(' '),
            textDirection: TextDirection.rtl,
            style: TextStyle(fontFamily: 'Amiri', fontSize: 26, height: 1.9, color: ink),
          ),
          if (meaning != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                meaning!,
                textDirection: rightToLeft ? TextDirection.rtl : TextDirection.ltr,
                style: TextStyle(fontSize: 14, height: 1.4, color: faint),
              ),
            ),
        ],
      ),
    );
  }
}

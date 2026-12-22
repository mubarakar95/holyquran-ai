import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/quran_types.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/audio_player_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/timing_report_provider.dart';
import '../common/app_ui.dart';
import '../common/report_timing_dialog.dart';

/// The floating player the reader shows while listening.
class AudioPlayerWidget extends ConsumerStatefulWidget {
  final VoidCallback? onStop;

  const AudioPlayerWidget({super.key, this.onStop});

  @override
  ConsumerState<AudioPlayerWidget> createState() => _AudioPlayerWidgetState();
}

class _AudioPlayerWidgetState extends ConsumerState<AudioPlayerWidget> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final audioState = ref.watch(audioPlayerProvider);
    final settings = ref.watch(settingsProvider);
    final colors = AppColors.fromMode(settings.theme);
    final language = settings.language;
    final hasTranslation = language.audio != null;

    final timingReports = ref.watch(timingReportProvider);
    final currentVerse = audioState.currentVerseKey;
    final isReported = currentVerse != null && timingReports.isAyahReported(currentVerse);

    final audioNotifier = ref.read(audioPlayerProvider.notifier);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: GlassPanel(
        colors: colors,
        radius: 32,
        padding: EdgeInsets.zero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Playhead Progress Bar
            if (audioState.duration > Duration.zero)
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 6, 28, 0),
                child: LinearProgressIndicator(
                  value: (audioState.position.inMilliseconds / audioState.duration.inMilliseconds).clamp(0.0, 1.0),
                  minHeight: 2.5,
                  borderRadius: BorderRadius.circular(2),
                  backgroundColor: colors.border,
                ),
              ),

            // Expanded controls (Speed, Repeat, Mode, Reciter)
            if (_isExpanded) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  children: [
                    // Reciter selector row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Reciter',
                          style: TextStyle(fontSize: 12, color: colors.muted),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButton<Reciter>(
                          isExpanded: true,
                          value: audioState.reciter,
                          underline: const SizedBox(),
                          dropdownColor: colors.surface,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colors.foreground,
                          ),
                          items: RECITERS.map((r) {
                            return DropdownMenuItem(
                              value: r,
                              child: Text('${r.name} (${r.arabicName})', overflow: TextOverflow.ellipsis),
                            );
                          }).toList(),
                          onChanged: (newReciter) {
                            if (newReciter != null) {
                              audioNotifier.setReciter(newReciter);
                            }
                          },
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 6),

                    // Audio Mode & Speed row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Mode Selector (Arabic, translation, both)
                        Row(
                          children: [
                            _buildModeChip('AR', AudioMode.arabic, audioState.audioMode, colors, () {
                              audioNotifier.setAudioMode(AudioMode.arabic);
                            }),
                            if (hasTranslation) ...[
                            const SizedBox(width: 4),
                            _buildModeChip(language.code.toUpperCase(), AudioMode.translation, audioState.audioMode, colors, () {
                              audioNotifier.setAudioMode(AudioMode.translation);
                            }),
                            const SizedBox(width: 4),
                            _buildModeChip('${language.code.toUpperCase()}+AR', AudioMode.both, audioState.audioMode, colors, () {
                              audioNotifier.setAudioMode(AudioMode.both);
                            }),
                            ],
                          ],
                        ),

                        // Speed selectors
                        Row(
                          children: [1.0, 1.25, 1.5, 2.0].map((spd) {
                            final curSpd = audioState.audioMode == AudioMode.translation
                                ? audioState.malayalamPlaybackRate
                                : audioState.arabicPlaybackRate;
                            final isSel = curSpd == spd;

                            return GestureDetector(
                              onTap: () {
                                if (audioState.audioMode == AudioMode.translation) {
                                  audioNotifier.setMalayalamSpeed(spd);
                                } else {
                                  audioNotifier.setArabicSpeed(spd);
                                }
                              },
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                decoration: BoxDecoration(
                                  color: isSel ? colors.accent : colors.background,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: isSel ? colors.accent : colors.border,
                                  ),
                                ),
                                child: Text(
                                  '${spd}x',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: isSel ? Colors.white : colors.foreground,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),

                    if (audioState.audioMode == AudioMode.both && language.code == 'ml') ...[
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: audioNotifier.toggleSegmentedMode,
                        child: Row(
                          children: [
                            Icon(
                              audioState.segmentedMode
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              size: 16,
                              color: audioState.segmentedMode ? const Color(0xFF10B981) : colors.muted,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Clause-by-Clause Sync',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: audioState.segmentedMode ? const Color(0xFF10B981) : colors.foreground,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    if (currentVerse != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: GestureDetector(
                            onTap: () => ReportTimingDialog.show(context, verseKey: currentVerse),
                            child: Row(
                              children: [
                                Icon(
                                  isReported ? Icons.flag_rounded : Icons.outlined_flag_rounded,
                                  size: 16,
                                  color: isReported ? Colors.amber : colors.muted,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    isReported ? 'Ayah $currentVerse Reported (Under Review)' : 'Report Timing Issue ($currentVerse)',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: isReported ? Colors.amber : colors.muted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ),
                          GestureDetector(
                            onTap: () => ReportTimingDialog.show(context, verseKey: currentVerse),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: (isReported ? Colors.amber : colors.accent).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: (isReported ? Colors.amber : colors.accent).withValues(alpha: 0.3),
                                ),
                              ),
                              child: Text(
                                isReported ? 'Status: Pending' : 'Report',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: isReported ? Colors.amber : colors.accent,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Divider(color: colors.border, height: 1),
            ],

            // Main Player Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  _stopButton(colors),
                  const SizedBox(width: 4),

                  // Playback controls (RTL: Left button advances to Next Ayah, Right button returns to Prev Ayah)
                  IconButton(
                    tooltip: 'Next Ayah',
                    onPressed: audioNotifier.nextAyah,
                    icon: Transform.scale(
                      scaleX: -1,
                      child: const Icon(Icons.skip_next_rounded, size: 24),
                    ),
                    color: colors.foreground,
                  ),

                  // Play / Pause
                  IconButton.filled(
                    tooltip: audioState.isPlaying ? 'Pause' : 'Play',
                    onPressed: () {
                      if (audioState.isPlaying) {
                        audioNotifier.pause();
                      } else {
                        audioNotifier.resume();
                      }
                    },
                    style: IconButton.styleFrom(
                      backgroundColor: colors.pill,
                      foregroundColor: colors.onPill,
                    ),
                    icon: audioState.isBuffering
                        ? SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(color: colors.onPill, strokeWidth: 2),
                          )
                        : Icon(
                            audioState.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            size: 24,
                          ),
                  ),

                  IconButton(
                    tooltip: 'Previous Ayah',
                    onPressed: audioNotifier.prevAyah,
                    icon: Transform.scale(
                      scaleX: -1,
                      child: const Icon(Icons.skip_previous_rounded, size: 24),
                    ),
                    color: colors.foreground,
                  ),

                  // Current Verse Tag
                  Expanded(
                    child: Text(
                      audioState.currentVerseKey == null
                          ? ''
                          : audioState.audioMode == AudioMode.both &&
                                  audioState.segmentedMode &&
                                  audioState.totalClauses > 1
                              ? '${audioState.currentVerseKey}  ${audioState.currentClauseIndex + 1}/${audioState.totalClauses}'
                              : audioState.currentVerseKey!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: AppText.eyebrow(colors.accent).copyWith(fontSize: 12),
                    ),
                  ),

                  // Repeat toggle
                  IconButton(
                    tooltip: 'Repeat',
                    onPressed: () {
                      final next = audioState.repeatMode == QuranRepeatMode.none
                          ? QuranRepeatMode.ayah
                          : audioState.repeatMode == QuranRepeatMode.ayah
                              ? QuranRepeatMode.page
                              : QuranRepeatMode.none;
                      audioNotifier.setRepeatMode(next);
                    },
                    icon: Icon(
                      audioState.repeatMode == QuranRepeatMode.ayah
                          ? Icons.repeat_one_rounded
                          : Icons.repeat_rounded,
                      size: 20,
                    ),
                    color: audioState.repeatMode != QuranRepeatMode.none ? colors.accent : colors.muted,
                  ),

                  // Expand / Collapse button
                  IconButton(
                    tooltip: 'Reciter and speed',
                    onPressed: () => setState(() => _isExpanded = !_isExpanded),
                    icon: Icon(
                      _isExpanded ? Icons.keyboard_arrow_down : Icons.tune_rounded,
                      size: 20,
                      color: isReported ? Colors.amber : colors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stopButton(AppColors colors) {
    return Semantics(
      button: true,
      label: 'Stop listening',
      child: GestureDetector(
        onTap: widget.onStop,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF7BE0B0), Color(0xFF0E895A)],
            ),
            boxShadow: [
              BoxShadow(color: colors.accent.withValues(alpha: 0.55), blurRadius: 16),
            ],
          ),
          child: const Icon(Icons.stop_rounded, color: Colors.white),
        ),
      ),
    );
  }

  Widget _buildModeChip(
    String label,
    AudioMode mode,
    AudioMode currentMode,
    AppColors colors,
    VoidCallback onTap,
  ) {
    final isSelected = currentMode == mode;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? colors.accent : colors.background,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? colors.accent : colors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.white : colors.foreground,
          ),
        ),
      ),
    );
  }
}

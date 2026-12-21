import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models/recitation.dart';
import '../core/services/tajweed_model.dart';
import '../core/tajweed/ai_notice.dart';
import '../core/tajweed/tajweed_check.dart';
import '../core/tajweed/tajweed_hints.dart';
import 'recite_provider.dart';
import 'service_providers.dart';

const _noticeKey = 'tajweed-notice-accepted';
const _enabledKey = 'tajweed-enabled';

enum TajweedModelStatus { checking, missing, downloading, ready, failed }

class TajweedState {
  final TajweedModelStatus model;
  final double progress;
  final String? error;

  /// The reciter has read the AI notice; the licence asks for it before first use.
  final bool noticeAccepted;
  final bool enabled;

  const TajweedState({
    this.model = TajweedModelStatus.checking,
    this.progress = 0,
    this.error,
    this.noticeAccepted = false,
    this.enabled = true,
  });

  /// Whether a take should run the tajweed model.
  bool get active => model == TajweedModelStatus.ready && noticeAccepted && enabled;

  TajweedState copyWith({TajweedModelStatus? model, double? progress, String? error, bool? noticeAccepted, bool? enabled}) =>
      TajweedState(
        model: model ?? this.model,
        progress: progress ?? this.progress,
        error: error,
        noticeAccepted: noticeAccepted ?? this.noticeAccepted,
        enabled: enabled ?? this.enabled,
      );
}

class TajweedNotifier extends StateNotifier<TajweedState> {
  final SharedPreferences _prefs;
  CancelToken? _cancel;
  late final Future<void> _checked;

  TajweedNotifier(this._prefs)
      : super(TajweedState(
          noticeAccepted: _prefs.getBool(_noticeKey) ?? false,
          enabled: _prefs.getBool(_enabledKey) ?? true,
        )) {
    _checked = _check();
  }

  /// Whether the next take should run the tajweed model, once it is known
  /// whether the model is on the phone.
  Future<bool> shouldRun() async {
    await _checked;
    return state.active;
  }

  Future<void> _check() async {
    final installed = await TajweedModel.installed();
    if (!mounted) return;
    state = state.copyWith(model: installed ? TajweedModelStatus.ready : TajweedModelStatus.missing);
  }

  void acceptNotice() {
    _prefs.setBool(_noticeKey, true);
    state = state.copyWith(noticeAccepted: true);
  }

  void setEnabled(bool on) {
    _prefs.setBool(_enabledKey, on);
    state = state.copyWith(enabled: on);
  }

  Future<void> download() async {
    if (state.model == TajweedModelStatus.downloading) return;
    final cancel = _cancel = CancelToken();
    state = state.copyWith(model: TajweedModelStatus.downloading, progress: 0);
    try {
      await TajweedModel.download(
        cancel: cancel,
        progress: (p) {
          if (mounted) state = state.copyWith(progress: p);
        },
      );
      if (mounted) state = state.copyWith(model: TajweedModelStatus.ready, progress: 1);
    } catch (e) {
      if (!mounted) return;
      final cancelled = e is DioException && CancelToken.isCancel(e);
      state = state.copyWith(
        model: cancelled ? TajweedModelStatus.missing : TajweedModelStatus.failed,
        error: cancelled
            ? null
            : e is TajweedDownloadError
                ? e.message
                : 'The download stopped. Check the connection and try again.',
      );
    } finally {
      _cancel = null;
    }
  }

  void cancelDownload() => _cancel?.cancel();

  Future<void> remove() async {
    await TajweedModel.remove();
    state = state.copyWith(model: TajweedModelStatus.missing, progress: 0);
  }
}

final tajweedProvider = StateNotifierProvider<TajweedNotifier, TajweedState>((ref) {
  return TajweedNotifier(ref.watch(localStorageServiceProvider).prefs);
});

/// How each ayah should sound, for the whole Quran (5 MB, parsed off the UI thread).
final tajweedReferenceProvider = FutureProvider<TajweedReference>((ref) async {
  final source = await rootBundle.loadString('assets/data/tajweed-reference.json');
  return compute(TajweedReference.parse, source);
});

/// The AI notice in every language, from the model's NOTICE file.
final aiNoticeProvider = FutureProvider<List<NoticeText>>((ref) async {
  return parseNotice(await rootBundle.loadString('assets/tajweed/NOTICE'));
});

String get deviceLanguage => PlatformDispatcher.instance.locale.languageCode;

/// The tajweed hints for a finished take, or null while there are none to give.
List<TajweedHint>? hintsFor(RecitationState take, TajweedReference reference) {
  final from = take.from;
  final heard = take.heardSounds;
  if (take.tajweed != TajweedStatus.done || from == null || heard == null) return null;
  final to = take.toAyah ?? from.ayah;
  final reached = take.furthest;

  // Leave out words the word checker already marked: they were said wrongly
  // or not at all, so their tajweed says nothing more.
  final skip = <String, Set<int>>{};
  for (final m in take.mistakes.values) {
    final end = m.to;
    for (var a = m.at.ayah; a <= end.ayah; a++) {
      final first = a == m.at.ayah ? m.at.word : 1;
      final last = a == end.ayah ? end.word : reference.wordsIn('${from.surah}:$a');
      for (var w = first; w <= last; w++) {
        (skip['${from.surah}:$a'] ??= {}).add(w - 1);
      }
    }
  }

  // The word checker confirms a word on hearing the next, so a take that got
  // to the second-last word reached the end.
  int? reachedAyah;
  int? reachedWord;
  if (reached != null) {
    final words = reference.wordsIn('${from.surah}:${reached.ayah}');
    final atEnd = reached.ayah == to && reached.word >= words - 1;
    if (!atEnd) {
      reachedAyah = reached.ayah;
      reachedWord = reached.word - 1;
    }
  } else {
    return const [];
  }

  return tajweedHints(
    reference: reference,
    surah: from.surah,
    from: from.ayah,
    to: to,
    heard: heard,
    reachedAyah: reachedAyah,
    reachedWord: reachedWord,
    skipWords: skip,
  );
}

/// Hints for the take in progress, once the tajweed model has reported.
final takeHintsProvider = Provider<List<TajweedHint>?>((ref) {
  final take = ref.watch(reciteProvider);
  final reference = ref.watch(tajweedReferenceProvider).valueOrNull;
  if (reference == null) return null;
  return hintsFor(take, reference);
});

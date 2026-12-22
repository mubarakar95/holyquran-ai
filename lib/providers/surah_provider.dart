import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models/ayah_ink.dart';
import '../core/models/quran_types.dart';
import 'quran_page_provider.dart';
import 'service_providers.dart';
import 'settings_provider.dart';

/// A surah as it is read from its own screen.
@immutable
class SurahText {
  final int number;

  /// The words of each ayah, for screen readers and copying.
  final List<String> ayahs;

  /// The mushaf page each ayah is on.
  final List<int> pages;

  const SurahText({required this.number, required this.ayahs, required this.pages});

  int get length => ayahs.length;
  String key(int ayah) => '$number:$ayah';
  int pageOf(int ayah) => pages[ayah - 1];
  Map<String, int> get pageOfKey => {for (var n = 1; n <= length; n++) key(n): pages[n - 1]};

  /// For the player.
  List<AyahInfo> get queue => [
        for (var n = 1; n <= length; n++)
          AyahInfo(
            number: n,
            text: ayahs[n - 1],
            numberInSurah: n,
            juz: 1,
            manzil: 1,
            ruku: 1,
            hizbQuarter: 1,
            sajda: false,
            surah: SurahInfo(
              number: number,
              name: '',
              englishName: '',
              englishNameTranslation: '',
              numberOfAyahs: length,
              revelationType: '',
            ),
          ),
      ];
}

final surahTextProvider = FutureProvider.family<SurahText, int>((ref, number) async {
  final data = ref.watch(quranDataServiceProvider);
  final (text, pages) = await (data.loadQuranText(), data.loadVersePageMap()).wait;
  final verses = text.firstWhere((s) => s['id'] == number)['verses'] as List;
  return SurahText(
    number: number,
    ayahs: [for (final verse in verses) verse['text'] as String],
    pages: [for (var n = 1; n <= verses.length; n++) pages['$number:$n']!],
  );
});

/// The ayahs of a page as the mushaf writes them.
final pageInkProvider = FutureProvider.family<Map<String, AyahInk>, int>(
  (ref, page) async => AyahInk.of(await ref.watch(qvpPageProvider(page).future)),
);

/// Translation of a surah in the reader's language. Empty when it can't be had.
final surahTranslationProvider = FutureProvider.autoDispose.family<Map<String, String>, int>((ref, surah) async {
  final language = ref.watch(settingsProvider.select((s) => s.language));
  try {
    return await ref.watch(meaningsServiceProvider).translation(language, surah);
  } catch (e) {
    debugPrint('Translation of surah $surah is not available: $e');
    return const {};
  }
});

/// Word meanings of a surah in the reader's language. Empty when they can't be
/// had.
final surahWordsProvider = FutureProvider.autoDispose.family<Map<String, List<String>>, int>((ref, surah) async {
  final language = ref.watch(settingsProvider.select((s) => s.language));
  try {
    return await ref.watch(meaningsServiceProvider).words(language, surah);
  } catch (e) {
    debugPrint('Word meanings of surah $surah are not available: $e');
    return const {};
  }
});

/// What stands with the Arabic on the surah screen.
enum SurahView { meaning, words, arabic }

const _viewKey = 'quran-surah-view';
const _placesKey = 'quran-surah-places';

class SurahViewNotifier extends StateNotifier<SurahView> {
  final SharedPreferences _prefs;

  SurahViewNotifier(this._prefs) : super(SurahView.values.asNameMap()[_prefs.getString(_viewKey)] ?? SurahView.meaning);

  void show(SurahView view) {
    state = view;
    _prefs.setString(_viewKey, view.name);
  }
}

final surahViewProvider = StateNotifierProvider<SurahViewNotifier, SurahView>(
  (ref) => SurahViewNotifier(ref.watch(localStorageServiceProvider).prefs),
);

/// The ayah reading stopped at in each surah left part way.
class SurahPlacesNotifier extends StateNotifier<Map<int, int>> {
  final SharedPreferences _prefs;

  SurahPlacesNotifier(this._prefs) : super(_load(_prefs));

  static Map<int, int> _load(SharedPreferences prefs) {
    try {
      final raw = jsonDecode(prefs.getString(_placesKey) ?? '{}') as Map<String, dynamic>;
      return {for (final e in raw.entries) int.parse(e.key): e.value as int};
    } catch (_) {
      return const {};
    }
  }

  /// Keeps [ayah] as the place in [surah], or forgets it when it is null.
  void keep(int surah, int? ayah) {
    if (state[surah] == ayah) return;
    state = {
      for (final e in state.entries)
        if (e.key != surah) e.key: e.value,
      if (ayah != null) surah: ayah,
    };
    _prefs.setString(_placesKey, jsonEncode({for (final e in state.entries) '${e.key}': e.value}));
  }
}

final surahPlacesProvider = StateNotifierProvider<SurahPlacesNotifier, Map<int, int>>(
  (ref) => SurahPlacesNotifier(ref.watch(localStorageServiceProvider).prefs),
);

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/meaning_language.dart';
import '../models/vocabulary_models.dart';
import 'quran_data_service.dart';

/// Word meanings and ayah translations, one surah at a time.
///
/// Each surah is fetched once in a language and kept on the phone, so it opens
/// offline afterwards. Malayalam word meanings are part of the app.
class MeaningsService {
  final QuranDataService _data;
  final Dio _dio;
  final Future<Directory> Function() _folder;

  MeaningsService(this._data, {Dio? dio, Future<Directory> Function()? folder})
      : _dio = dio ?? Dio(),
        _folder = folder ?? getApplicationSupportDirectory;

  final Map<String, Future<Map<String, dynamic>>> _open = {};

  static const _perPage = 50;

  static final _options = Options(
    sendTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 15),
  );

  /// `surah:ayah` to the meaning of each word, in the mushaf's word order.
  Future<Map<String, List<String>>> words(MeaningLanguage language, int surah) async {
    final from = language.wordLanguage;
    if (from.code == 'ml') {
      final all = await _data.loadMalayalamWords();
      return {
        for (final e in all.entries)
          if (e.key.startsWith('$surah:')) e.key: e.value,
      };
    }
    final raw = await _kept('words-${from.code}-$surah', () => _fetchWords(from.code, surah));
    return {for (final e in raw.entries) e.key: List<String>.from(e.value as List)};
  }

  /// `surah:ayah` to its translation.
  Future<Map<String, String>> translation(MeaningLanguage language, int surah) async {
    final raw = await _kept('ayahs-${language.edition}-$surah', () => _fetchTranslation(language.edition, surah));
    return raw.cast<String, String>();
  }

  Future<Map<String, dynamic>> _fetchWords(String code, int surah) async {
    Future<Map<String, dynamic>> page(int n) async {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://api.quran.com/api/v4/verses/by_chapter/$surah',
        queryParameters: {
          'words': 'true',
          'language': code,
          'per_page': _perPage,
          'page': n,
          'word_fields': 'char_type_name',
        },
        options: _options,
      );
      return res.data!;
    }

    final first = await page(1);
    final pages = (first['pagination'] as Map)['total_pages'] as int? ?? 1;
    final rest = await Future.wait([for (var n = 2; n <= pages; n++) page(n)]);
    return {
      for (final body in [first, ...rest])
        for (final verse in body['verses'] as List)
          verse['verse_key'] as String: [
            for (final word in verse['words'] as List)
              // The ayah's end marker is listed as a word too.
              if (word['char_type_name'] == 'word') (word['translation']?['text'] as String? ?? '').trim(),
          ],
    };
  }

  Future<Map<String, dynamic>> _fetchTranslation(String edition, int surah) async {
    final res = await _dio.get<Map<String, dynamic>>(
      'https://api.alquran.cloud/v1/surah/$surah/$edition',
      options: _options,
    );
    return {
      for (final ayah in (res.data!['data'] as Map)['ayahs'] as List)
        '$surah:${ayah['numberInSurah']}': (ayah['text'] as String? ?? '').trim(),
    };
  }

  /// From memory, else from the phone, else fetched and kept.
  Future<Map<String, dynamic>> _kept(String name, Future<Map<String, dynamic>> Function() fetch) {
    final running = _open[name];
    if (running != null) return running;
    final next = _load(name, fetch);
    _open[name] = next;
    // A failed fetch is not remembered, so it is tried again next time.
    next.then<void>((_) {}, onError: (Object _) {
      _open.remove(name);
    });
    return next;
  }

  Future<Map<String, dynamic>> _load(String name, Future<Map<String, dynamic>> Function() fetch) async {
    File? file;
    try {
      file = File('${(await _folder()).path}/meanings/$name.json');
      if (await file.exists()) return jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('Meanings kept as $name could not be read: $e');
    }
    final fetched = await fetch();
    if (fetched.isEmpty) throw StateError('No meanings came back for $name');
    try {
      await file?.parent.create(recursive: true);
      final part = File('${file!.path}.part');
      await part.writeAsString(jsonEncode(fetched));
      await part.rename(file.path);
    } catch (e) {
      debugPrint('Meanings for $name could not be kept: $e');
    }
    return fetched;
  }

  /// [words] with their meanings in [language].
  ///
  /// The list ships with Malayalam meanings, which also say where in an ayah
  /// each word sits; the other languages are read from that same place. Words
  /// with no meaning there are left out.
  Future<List<VocabularyWord>> translateVocabulary(List<VocabularyWord> words, MeaningLanguage language) async {
    if (language.wordLanguage.code == 'ml') return words;
    final places = await _data.loadMalayalamWords();

    // Reuse surahs already needed, then prefer short ones: fewer to fetch.
    final wanted = <int>{};
    String placeFor(VocabularyWord word) {
      int surahOf(String key) => int.parse(key.split(':').first);
      final reused = word.verses.where((k) => wanted.contains(surahOf(k))).firstOrNull;
      final chosen = reused ?? word.verses.reduce((a, b) => surahOf(b) > surahOf(a) ? b : a);
      wanted.add(surahOf(chosen));
      return chosen;
    }

    final chosen = [
      for (final word in words)
        if (word.verses.isNotEmpty) (word, placeFor(word)),
    ];
    final meanings = <String, List<String>>{};
    await Future.wait([
      for (final surah in wanted) this.words(language, surah).then(meanings.addAll),
    ]);

    return [
      for (final (word, key) in chosen)
        if (_meaningAt(word, places[key], meanings[key]) case final meaning?) word.withMeaning(meaning),
    ];
  }

  static String? _meaningAt(VocabularyWord word, List<String>? places, List<String>? meanings) {
    if (places == null || meanings == null) return null;
    final start = places.indexWhere((m) => m.trim() == word.meaning.trim());
    if (start < 0 || start + word.wordCount > meanings.length) return null;
    final text = meanings.sublist(start, start + word.wordCount).where((m) => m.isNotEmpty).join(' ');
    return text.isEmpty ? null : text;
  }
}

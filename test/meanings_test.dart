import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_easy_native/core/models/meaning_language.dart';
import 'package:quran_easy_native/core/models/vocabulary_models.dart';
import 'package:quran_easy_native/core/services/meanings_service.dart';
import 'package:quran_easy_native/core/services/quran_data_service.dart';

/// Answers like the two services, and can be cut off.
class _Web implements HttpClientAdapter {
  final asked = <Uri>[];
  bool offline = false;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    asked.add(options.uri);
    if (offline) throw const SocketException('offline');
    final page = options.uri.queryParameters['page'];
    final json = options.uri.host == 'api.quran.com'
        ? {
            'pagination': {'total_pages': 2},
            'verses': [
              {
                'verse_key': '112:$page',
                'words': [
                  {
                    'char_type_name': 'word',
                    'translation': {'text': 'Say'}
                  },
                  {
                    'char_type_name': 'word',
                    'translation': {'text': null}
                  },
                  {
                    'char_type_name': 'end',
                    'translation': {'text': '(1)'}
                  },
                ],
              },
            ],
          }
        : {
            'data': {
              'ayahs': [
                {'numberInSurah': 1, 'text': ' De ki '},
              ],
            },
          };
    return ResponseBody.fromString(jsonEncode(json), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

class _Data extends QuranDataService {
  @override
  Future<Map<String, List<String>>> loadMalayalamWords() async => {
        '112:1': ['പറയുക', 'അവൻ'],
        '2:1': ['x'],
      };
}

void main() {
  late Directory folder;
  late _Web web;
  MeaningsService service() =>
      MeaningsService(_Data(), dio: Dio()..httpClientAdapter = web, folder: () async => folder);
  final turkish = MeaningLanguage.byCode('tr');

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('meanings');
    web = _Web();
  });
  tearDown(() => folder.delete(recursive: true));

  test('gathers every page of words and drops the ayah end marker', () async {
    final words = await service().words(turkish, 112);
    expect(words, {
      '112:1': ['Say', ''],
      '112:2': ['Say', ''],
    });
    expect(web.asked.every((u) => u.queryParameters['language'] == 'tr'), isTrue);
  });

  test('a surah fetched once opens offline after a restart', () async {
    await service().translation(turkish, 112);
    web.offline = true;
    expect(await service().translation(turkish, 112), {'112:1': 'De ki'});
    expect(web.asked, hasLength(1));
  });

  test('a failed fetch is tried again', () async {
    final meanings = service();
    web.offline = true;
    await expectLater(meanings.translation(turkish, 112), throwsA(anything));
    web.offline = false;
    expect(await meanings.translation(turkish, 112), isNotEmpty);
  });

  test('Malayalam words need no connection, only that surah', () async {
    web.offline = true;
    final words = await service().words(MeaningLanguage.byCode('ml'), 112);
    expect(words.keys, ['112:1']);
  });

  test('vocabulary takes its meaning from the same place in the ayah', () async {
    final word = VocabularyWord.fromJson({
      'id': '1',
      'arabic': 'قُلْ',
      'malayalam': 'പറയുക',
      'verses': ['112:1'],
    });
    final made = await service().translateVocabulary([word], turkish);
    expect(made.single.meaning, 'Say');
  });

  test('follows the phone, and falls back to English', () {
    expect(MeaningLanguage.forLocale('fr').code, 'fr');
    expect(MeaningLanguage.forLocale('ja').code, 'en');
    expect({for (final l in meaningLanguages) l.code}, hasLength(meaningLanguages.length));
  });
}

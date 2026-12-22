import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Talks to the AI service in `ai/`. The reader's own Gemini key is sent with
/// each question; the service does not store it.
///
/// Release builds show the feature only when built with
/// `--dart-define=QURAN_AI_URL=https://...`. Debug builds default to a service
/// running on the development computer (`sh ai/run.sh`).
class AskService {
  AskService({String? baseUrl, http.Client? client})
      : baseUrl = baseUrl ?? defaultUrl,
        _client = client ?? http.Client();

  static const _defined = String.fromEnvironment('QURAN_AI_URL');

  static String get defaultUrl {
    if (_defined.isNotEmpty) return _defined;
    if (!kDebugMode) return '';
    // The Android emulator reaches the computer at 10.0.2.2.
    return defaultTargetPlatform == TargetPlatform.android ? 'http://10.0.2.2:8000' : 'http://127.0.0.1:8000';
  }

  static bool get enabled => defaultUrl.isNotEmpty;

  final String baseUrl;
  final http.Client _client;

  /// Emits what the service is searching for, then one [AskAnswer].
  Stream<AskEvent> ask(String question, String apiKey, {String language = 'auto'}) async* {
    final request = http.Request('POST', Uri.parse('$baseUrl/ask/stream'))
      ..headers['content-type'] = 'application/json'
      ..headers['x-gemini-key'] = apiKey
      ..body = jsonEncode({'question': question, 'language': language});

    final http.StreamedResponse response;
    try {
      response = await _client.send(request).timeout(const Duration(seconds: 20));
    } catch (_) {
      throw const AskException('The AI service cannot be reached. Check your connection.');
    }
    if (response.statusCode != 200) {
      final body = await response.stream.bytesToString();
      throw AskException(_detail(body) ?? 'The AI service answered ${response.statusCode}.');
    }
    final lines = response.stream
        .timeout(const Duration(seconds: 90))
        .transform(utf8.decoder)
        .transform(const LineSplitter());
    var answered = false;
    try {
      await for (final event in parseEvents(lines)) {
        answered = answered || event is AskAnswer;
        yield event;
      }
    } on TimeoutException {
      throw const AskException('The answer took too long. Please try again.');
    }
    if (!answered) throw const AskException('The answer was cut off. Please try again.');
  }

  static String? _detail(String body) {
    try {
      final detail = (jsonDecode(body) as Map)['detail'];
      return detail is String ? detail : null;
    } catch (_) {
      return null;
    }
  }

  /// Server-sent events: an `event:` line followed by a `data:` line.
  static Stream<AskEvent> parseEvents(Stream<String> lines) async* {
    var name = '';
    await for (final line in lines) {
      if (line.startsWith('event: ')) {
        name = line.substring(7);
      } else if (line.startsWith('data: ')) {
        final data = jsonDecode(line.substring(6)) as Map<String, dynamic>;
        if (name == 'status') yield AskSearching(data['searching'] as String);
        if (name == 'answer') yield AskAnswer.fromJson(data);
        if (name == 'error') throw AskException(data['detail'] as String);
      }
    }
  }
}

class AskException implements Exception {
  const AskException(this.message);
  final String message;

  @override
  String toString() => message;
}

sealed class AskEvent {
  const AskEvent();
}

class AskSearching extends AskEvent {
  const AskSearching(this.query);
  final String query;
}

class AskPoint {
  const AskPoint(this.text, this.refs);
  final String text;
  final List<String> refs;
}

class AskAyah {
  const AskAyah({required this.key, required this.surahName, required this.en, required this.ml});
  final String key;
  final String surahName;
  final String en;
  final String ml;
}

class AskAnswer extends AskEvent {
  const AskAnswer({required this.kind, required this.message, required this.notice, required this.points, required this.ayahs});

  /// answer, ruling, off_topic or not_found.
  final String kind;
  final String message;
  final String notice;
  final List<AskPoint> points;
  final List<AskAyah> ayahs;

  bool get found => kind == 'answer' && points.isNotEmpty;

  Map<String, dynamic> toJson() => {
        'kind': kind,
        'message': message,
        'notice': notice,
        'points': [
          for (final p in points) {'text': p.text, 'refs': p.refs},
        ],
        'ayahs': [
          for (final a in ayahs) {'key': a.key, 'surah_name': a.surahName, 'en': a.en, 'ml': a.ml},
        ],
      };

  factory AskAnswer.fromJson(Map<String, dynamic> json) => AskAnswer(
        kind: json['kind'] as String,
        message: json['message'] as String,
        notice: json['notice'] as String,
        points: [
          for (final p in json['points'] as List)
            AskPoint(p['text'] as String, List<String>.from(p['refs'] as List)),
        ],
        ayahs: [
          for (final a in json['ayahs'] as List)
            AskAyah(
              key: a['key'] as String,
              surahName: a['surah_name'] as String,
              en: a['en'] as String,
              ml: a['ml'] as String,
            ),
        ],
      );
}

// Placeholder texts only; no Quran wording is invented in tests.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_easy_native/core/services/ask_service.dart';
import 'package:quran_easy_native/core/services/local_storage_service.dart';
import 'package:quran_easy_native/providers/service_providers.dart';
import 'package:quran_easy_native/ui/ask/ask_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

String sse(String event, Map<String, Object> data) => 'event: $event\ndata: ${jsonEncode(data)}\n\n';

final answer = <String, Object>{
  'kind': 'answer',
  'message': '',
  'notice': 'A summary only.',
  'points': [
    {'text': 'Sample point.', 'refs': ['1:1']},
  ],
  'ayahs': [
    {'key': '1:1', 'surah_name': 'Sample', 'en': 'english placeholder', 'ml': 'മലയാളം'},
  ],
};

AskService service(int status, String body, [void Function(http.BaseRequest)? seen]) => AskService(
      baseUrl: 'http://service',
      client: MockClient.streaming((request, _) async {
        seen?.call(request);
        return http.StreamedResponse(Stream.value(utf8.encode(body)), status);
      }),
    );

/// Stands in for the network on the screen tests.
class FakeAsk extends AskService {
  FakeAsk() : super(baseUrl: 'http://service');

  String? usedKey;

  @override
  Stream<AskEvent> ask(String question, String apiKey, {String language = 'auto'}) {
    usedKey = apiKey;
    return Stream.value(AskAnswer.fromJson(answer));
  }
}

void main() {
  test('sends the key as a header and reads progress then the answer', () async {
    http.BaseRequest? sent;
    final events = await service(200, sse('status', {'searching': 'x'}) + sse('answer', answer), (r) => sent = r)
        .ask('question', 'my-key')
        .toList();
    expect(sent!.headers['x-gemini-key'], 'my-key');
    expect(sent!.url.toString(), 'http://service/ask/stream');
    expect(events.first, isA<AskSearching>());
    expect((events.last as AskAnswer).points.single.refs, ['1:1']);
  });

  test('reports service errors and a cut-off answer', () async {
    for (final (status, body, message) in [
      (401, '{"detail":"Add your Gemini API key."}', 'Add your Gemini API key.'),
      (200, sse('error', {'detail': 'Quota used up.'}), 'Quota used up.'),
      (200, sse('status', {'searching': 'x'}), 'The answer was cut off. Please try again.'),
    ]) {
      await expectLater(
        service(status, body).ask('question', 'k').toList(),
        throwsA(isA<AskException>().having((e) => e.message, 'message', message)),
      );
    }
  });

  Future<void> pump(WidgetTester tester, {required String key, AskService? ask, double textScale = 1}) async {
    SharedPreferences.setMockInitialValues({if (key.isNotEmpty) 'gemini-api-key': key});
    final storage = await LocalStorageService.create();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStorageServiceProvider.overrideWithValue(storage),
        askServiceProvider.overrideWithValue(ask ?? FakeAsk()),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const AskScreen(),
      ),
    ));
  }

  testWidgets('asks for a key first', (tester) async {
    await pump(tester, key: '');
    expect(find.text('Add Gemini key'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('adding a key from Ask does not turn on audio sync', (tester) async {
    // The square test font is far wider than a real one and would overflow the dialog.
    await pump(tester, key: '', textScale: 0.5);
    await tester.tap(find.text('Add Gemini key'));
    await tester.pumpAndSettle();
    expect(find.text('Clause Synchronization'), findsNothing);
    await tester.enterText(find.byType(TextField), 'my-key');
    await tester.tap(find.text('Save & Connect'));
    await tester.pumpAndSettle();
    expect(find.textContaining('AI Synchronization enabled'), findsNothing);
    expect(find.text('Ask'), findsOneWidget);
  });

  testWidgets('shows the cited answer', (tester) async {
    final ask = FakeAsk();
    await pump(tester, key: 'my-key', ask: ask);
    await tester.enterText(find.byType(TextField), 'a question');
    await tester.tap(find.text('Ask'));
    await tester.pumpAndSettle();
    expect(ask.usedKey, 'my-key');
    expect(find.text('Sample point.  [1:1]'), findsOneWidget);
    expect(find.text('Sample 1:1'), findsOneWidget);
    expect(find.text('english placeholder'), findsOneWidget);
    expect(find.text('A summary only.'), findsOneWidget);
  });
}

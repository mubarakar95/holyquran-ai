// Placeholder texts only; no Quran wording is invented in tests.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_easy_native/core/services/ask_service.dart';
import 'package:quran_easy_native/core/services/local_storage_service.dart';
import 'package:quran_easy_native/providers/ask_provider.dart';
import 'package:quran_easy_native/providers/audio_player_provider.dart';
import 'package:quran_easy_native/providers/service_providers.dart';
import 'package:quran_easy_native/ui/ask/ask_bar.dart';
import 'package:quran_easy_native/ui/ask/ask_screen.dart';
import 'package:quran_easy_native/ui/ask/surah_ring.dart';
import 'package:quran_easy_native/ui/common/light.dart';
import 'package:shared_preferences/shared_preferences.dart';

String sse(String event, Map<String, Object> data) => 'event: $event\ndata: ${jsonEncode(data)}\n\n';

final answer = <String, Object>{
  'kind': 'answer',
  'message': '',
  'notice': 'A summary only.',
  'points': [
    {
      'text': 'Sample point.',
      'refs': ['1:1']
    },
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
  FakeAsk([this.reply]) : super(baseUrl: 'http://service');

  final Stream<AskEvent> Function()? reply;
  String? usedKey;
  final asked = <String>[];

  @override
  Stream<AskEvent> ask(String question, String apiKey, {String language = 'auto'}) {
    usedKey = apiKey;
    asked.add(question);
    return reply?.call() ?? Stream.value(AskAnswer.fromJson(answer));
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

  setUp(() => Ambient.still = true);

  Future<void> pump(
    WidgetTester tester, {
    required String key,
    AskService? ask,
    double textScale = 1,
    Map<String, Object> saved = const {},
  }) async {
    SharedPreferences.setMockInitialValues(
        {if (key.isNotEmpty) 'gemini-api-key': key, 'quran-language': 'en', ...saved});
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
        home: const Scaffold(body: AskScreen()),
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
    expect(find.byType(AskBar), findsOneWidget);
  });

  Future<void> askAbout(WidgetTester tester, String question) async {
    await tester.enterText(find.byType(TextField), question);
    await tester.pump();
    await tester.tap(find.byTooltip('Ask'));
    await tester.pump();
  }

  testWidgets('shows the cited answer', (tester) async {
    final ask = FakeAsk();
    await pump(tester, key: 'my-key', ask: ask);
    await askAbout(tester, 'a question');
    await tester.pumpAndSettle();
    expect(ask.usedKey, 'my-key');
    expect(find.text('a question'), findsOneWidget);
    expect(find.text('Sample point.'), findsOneWidget);
    expect(find.text('Al-Fatihah 1:1'), findsOneWidget);
    expect(find.text('1 ayah from 1 surah'), findsOneWidget);
    expect(find.text('A summary only.'), findsOneWidget);
    expect(tester.widget<SurahRing>(find.byType(SurahRing)).cited, {1});
    await tester.scrollUntilVisible(find.text('english placeholder'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('english placeholder'), findsOneWidget);
  });

  testWidgets('tells what it searches for, and can be stopped to ask another way', (tester) async {
    final events = StreamController<AskEvent>();
    addTearDown(events.close);
    await pump(tester, key: 'my-key', ask: FakeAsk(() => events.stream));
    await askAbout(tester, 'a question');
    expect(find.text('Reading your question'), findsOneWidget);
    expect(tester.widget<SurahRing>(find.byType(SurahRing)).searching, isTrue);
    events.add(const AskSearching('first words'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Looking for “first words”'), findsOneWidget);

    await tester.tap(find.byTooltip('Stop'));
    await tester.pumpAndSettle();
    expect(events.hasListener, isFalse);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'a question');
    expect(tester.widget<SurahRing>(find.byType(SurahRing)).searching, isFalse);
  });

  testWidgets('after a failure the same question can be asked again', (tester) async {
    var tries = 0;
    final ask = FakeAsk(
      () =>
          tries++ == 0 ? Stream.error(const AskException('No answer now.')) : Stream.value(AskAnswer.fromJson(answer)),
    );
    await pump(tester, key: 'my-key', ask: ask);
    await askAbout(tester, 'a question');
    await tester.pumpAndSettle();
    expect(find.text('No answer now.'), findsOneWidget);
    await tester.ensureVisible(find.text('Try again'));
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(ask.asked, ['a question', 'a question']);
    expect(find.text('Sample point.'), findsOneWidget);
  });

  testWidgets('a source leads to its ayah, and the page keeps up with the recitation', (tester) async {
    final keys = [for (var i = 1; i <= 7; i++) '1:$i'];
    final many = {
      ...answer,
      'points': [
        {'text': 'Sample point.', 'refs': keys},
      ],
      'ayahs': [
        for (final key in keys) {'key': key, 'surah_name': 'Al-Fatihah', 'en': 'english $key', 'ml': ''},
      ],
    };
    await pump(tester, key: 'my-key', ask: FakeAsk(() => Stream.value(AskAnswer.fromJson(many))));
    await askAbout(tester, 'a question');
    await tester.pumpAndSettle();
    final screen = tester.getRect(find.byType(AskScreen));
    double top(String key) => tester.getTopLeft(find.text('english $key', skipOffstage: false)).dy;
    expect(top('1:5'), greaterThan(screen.bottom));

    await tester.tap(find.text('Al-Fatihah 1:5'));
    await tester.pumpAndSettle();
    expect(top('1:5'), inInclusiveRange(screen.top, screen.center.dy));

    final player = ProviderScope.containerOf(tester.element(find.byType(AskScreen))).read(audioPlayerProvider.notifier);
    void recite(String key) =>
        // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
        player.state = player.state.copyWith(currentVerseKey: () => key, isPlaying: true);
    recite('1:1');
    await tester.pumpAndSettle();
    recite('1:2');
    await tester.pumpAndSettle();
    expect(top('1:2'), inInclusiveRange(screen.top, screen.center.dy));
  });

  testWidgets('a ruling is left to a scholar, and is not kept', (tester) async {
    final refusal = {...answer, 'kind': 'ruling', 'message': 'Ask a scholar.', 'points': [], 'ayahs': []};
    await pump(tester, key: 'my-key', ask: FakeAsk(() => Stream.value(AskAnswer.fromJson(refusal))));
    await askAbout(tester, 'a question');
    await tester.pumpAndSettle();
    expect(find.text('A question for a scholar'), findsOneWidget);
    expect(find.text('Ask a scholar.'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).containsKey('quran-asked'), isFalse);
  });

  testWidgets('an earlier answer opens again without asking, and can be cleared', (tester) async {
    final ask = FakeAsk();
    await pump(tester, key: 'my-key', ask: ask);
    await askAbout(tester, 'a question');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New question'));
    await tester.pumpAndSettle();
    final row = find.text('a question');
    await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 ayah  ·  Today'), findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('Sample point.'), findsOneWidget);
    expect(ask.asked, hasLength(1));

    final saved = (await SharedPreferences.getInstance()).getString('quran-asked')!;
    await tester.pumpWidget(const SizedBox());
    await pump(tester, key: 'my-key', saved: {'quran-asked': saved});
    await tester.pumpAndSettle();
    final clear = find.text('Clear');
    await tester.scrollUntilVisible(clear, 200, scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(find.text('a question'), findsNothing);
    expect((await SharedPreferences.getInstance()).containsKey('quran-asked'), isFalse);
  });

  test('an answer is the same after it was saved', () {
    final asked = Asked(question: 'q', answer: AskAnswer.fromJson(answer), at: DateTime(2026, 12, 22));
    final json = jsonEncode(asked);
    expect(jsonEncode(Asked.fromJson(jsonDecode(json) as Map<String, dynamic>)), json);
  });

  for (final (name, size, text) in [
    ('a small phone', const Size(320, 568), 1.0),
    ('large text', const Size(375, 667), 1.8),
    ('a tablet', const Size(1180, 820), 1.0),
  ]) {
    testWidgets('fits $name', (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(tester, key: '', textScale: text);
      expect(tester.takeException(), isNull, reason: 'without a key');
      await tester.pumpWidget(const SizedBox());
      await pump(tester, key: 'my-key', textScale: text);
      expect(tester.takeException(), isNull, reason: 'at rest');
      await askAbout(tester, 'a rather longer question about something in the Quran ' * 5);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'answered');
    });
  }
}

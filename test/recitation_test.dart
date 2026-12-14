import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_easy_native/core/models/recitation.dart';
import 'package:quran_easy_native/ui/mushaf/page_turner.dart';

Map<String, dynamic> heard(int ayah, int word, {String state = 'locked'}) =>
    {'type': 'position', 'state': state, 'heard': {'surah': 1, 'ayah': ayah, 'word': word}};

Map<String, dynamic> mistake(String id, String state, int word) => {
      'type': 'mistake',
      'id': id,
      'state': state,
      'kind': 'omitted_word',
      'location': {'surah': 1, 'ayah': 3, 'word': word},
    };

void main() {
  const start = RecitationState(status: ReciteStatus.loading, from: WordRef(1, 2, 1));

  test('words from the first ayah up to the furthest heard count as recited', () {
    var state = start.apply({'type': 'listening'});
    expect(state.status, ReciteStatus.listening);

    state = state.apply(heard(3, 2)).apply(heard(2, 2));
    expect(state.current, const WordRef(1, 2, 2));
    expect(state.furthest, const WordRef(1, 3, 2));
    expect(state.recited(const WordRef(1, 2, 4)), isTrue);
    expect(state.recited(const WordRef(1, 4, 1)), isFalse);
    expect(state.recited(const WordRef(1, 1, 1)), isFalse);
  });

  test('a place the checker is unsure of, or before the take, is not marked', () {
    final state = start
        .apply({'type': 'listening'})
        .apply(heard(4, 1, state: 'ambiguous'))
        .apply(heard(1, 1));
    expect(state.furthest, isNull);
  });

  test('a resolved mistake is taken down and the final list replaces the rest', () {
    var state = start.apply({'type': 'listening'}).apply(mistake('a', 'confirmed', 1)).apply(mistake('b', 'suspected', 2));
    expect(state.mistakes.keys, ['a', 'b']);

    state = state.apply(mistake('b', 'resolved', 2));
    expect(state.mistakes.keys, ['a']);

    state = state.apply({'type': 'done', 'mistakes': []});
    expect(state.status, ReciteStatus.done);
    expect(state.mistakes, isEmpty);
  });

  test('a skipped passage covers every word it names', () {
    final state = start.apply({'type': 'listening'}).apply({
      ...mistake('a', 'confirmed', 2),
      'kind': 'skipped_passage',
      'end': {'surah': 1, 'ayah': 4, 'word': 2},
    });
    final skipped = state.mistakes['a']!;
    expect(skipped.includes(const WordRef(1, 3, 1)), isFalse);
    expect(skipped.includes(const WordRef(1, 3, 2)), isTrue);
    expect(skipped.includes(const WordRef(1, 4, 2)), isTrue);
    expect(skipped.includes(const WordRef(1, 4, 3)), isFalse);
    expect(skipped.where, 'ayah 3, word 2 to ayah 4, word 2');
  });

  test('15:7 keeps the page numbering', () {
    expect(WordRef.fromChecker({'surah': 15, 'ayah': 7, 'word': 3}), const WordRef(15, 7, 2));
    expect(WordRef.fromChecker({'surah': 15, 'ayah': 7, 'word': 1}), const WordRef(15, 7, 1));
  });

  group('page turning', () {
    Future<List<int>> pump(WidgetTester tester, {int page = 3}) async {
      final turned = <int>[];
      var shown = page;
      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) => PageTurner(
              page: shown,
              background: Colors.white,
              paper: Colors.grey,
              builder: (n) => Center(child: Text('page $n')),
              onTurned: (n) => setState(() {
                turned.add(n);
                shown = n;
              }),
            ),
          ),
        ),
      ));
      return turned;
    }

    testWidgets('dragging right goes forward and left goes back, as in an Arabic book', (tester) async {
      final turned = await pump(tester);
      await tester.fling(find.byType(PageTurner), const Offset(500, 0), 1200);
      await tester.pumpAndSettle();
      expect(turned, [4]);
      expect(find.text('page 4'), findsOneWidget);
      expect(find.text('page 3'), findsNothing);

      await tester.fling(find.byType(PageTurner), const Offset(-500, 0), 1200);
      await tester.pumpAndSettle();
      expect(turned, [4, 3]);
    });

    testWidgets('can be taken down before any page was turned', (tester) async {
      await pump(tester);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });

    testWidgets('a short drag falls back, and there is nothing before page 1', (tester) async {
      final turned = await pump(tester, page: 1);
      await tester.timedDrag(find.byType(PageTurner), const Offset(60, 0), const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await tester.fling(find.byType(PageTurner), const Offset(-500, 0), 1200);
      await tester.pumpAndSettle();
      expect(turned, isEmpty);
      expect(find.text('page 1'), findsOneWidget);
    });
  });
}

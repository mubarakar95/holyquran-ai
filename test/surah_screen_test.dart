import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_easy_native/core/models/ayah_ink.dart';
import 'package:quran_easy_native/core/models/quran_types.dart';
import 'package:quran_easy_native/core/models/qvp_models.dart';
import 'package:quran_easy_native/core/models/surah_pages.dart';
import 'package:quran_easy_native/core/services/local_storage_service.dart';
import 'package:quran_easy_native/core/theme/app_theme.dart';
import 'package:quran_easy_native/providers/app_tab_provider.dart';
import 'package:quran_easy_native/providers/audio_player_provider.dart';
import 'package:quran_easy_native/providers/quran_page_provider.dart';
import 'package:quran_easy_native/providers/service_providers.dart';
import 'package:quran_easy_native/providers/surah_provider.dart';
import 'package:quran_easy_native/ui/explore/ayah_ink_view.dart';
import 'package:quran_easy_native/ui/explore/explore_screen.dart';
import 'package:quran_easy_native/ui/explore/surah_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

QvpDecodedPage pageOf(int n) =>
    QvpDecoder.decode(File('assets/data/qvp/${'$n'.padLeft(3, '0')}.qvp').readAsBytesSync());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ink', () {
    test('no word, mark or ayah of the mushaf is left out', () {
      var ayahs = 0;
      for (var n = 1; n <= TOTAL_PAGES; n++) {
        final page = pageOf(n);
        final ink = AyahInk.of(page);
        ayahs += ink.length;
        expect(ink.values.fold(0, (sum, a) => sum + a.words.length), page.words.length, reason: 'words of page $n');
        expect(
          ink.values.fold(0, (sum, a) => sum + a.words.fold(0, (sum, w) => sum + w.paths.length)),
          page.words.fold(0, (sum, w) => sum + w.nPaths),
          reason: 'strokes of page $n',
        );
        for (final MapEntry(:key, :value) in ink.entries) {
          expect([value.ring.paths, value.number.paths], everyElement(isNotEmpty), reason: 'the ring of $key');
        }
      }
      expect(ayahs, 6236);
    });

    test('surahs open on the page that carries their heading', () async {
      final box = ProviderContainer();
      addTearDown(box.dispose);
      final pages = await box.read(quranDataServiceProvider).loadVersePageMap();
      expect(SURAH_PAGE_MAP, {for (var surah = 1; surah <= 114; surah++) surah: pages['$surah:1']});
    });

    test('Makkah and Madinah are as the mushaf says', () {
      for (var surah = 1; surah <= 114; surah++) {
        final page = pageOf(SURAH_PAGE_MAP[surah]!);
        final heading = page.decorations.firstWhere((d) => d.decoration == 1 && d.surah == surah);
        expect(heading.text.contains('madinah'), MADINAN_SURAHS.contains(surah), reason: 'surah $surah');
        expect(HeadingInk.meaning(page, surah), isNotEmpty);
        expect(HeadingInk.basmala(page, surah) == null, surah == 1 || surah == 9);
      }
    });

    test('words keep their order and stay on the page, however wide it is', () {
      final longest = AyahInk.of(pageOf(48))['2:282']!;
      for (final (width, size) in [(280.0, 1.5), (330.0, 1.5), (330.0, 3.0), (700.0, 0.9)]) {
        final lines = InkLines.set(longest, width: width, size: size);
        for (var i = 0; i < longest.words.length; i++) {
          final box = lines.boxes[i];
          expect(box.left, greaterThan(-0.5), reason: 'word $i at $width');
          expect(box.right, lessThan(width + 0.5));
          if (i == 0) continue;
          expect(lines.lineOf[i] - lines.lineOf[i - 1], inInclusiveRange(0, 1));
          if (lines.lineOf[i] == lines.lineOf[i - 1]) expect(box.right, lessThan(lines.boxes[i - 1].right));
        }
        expect(lines.ringBox.left, greaterThan(-0.5));
        expect(lines.ringBox.right, lessThanOrEqualTo(lines.boxes.last.left));
      }
    });

    test('a word without a meaning stands with the one before', () {
      final ink = AyahInk.of(pageOf(604))['112:1']!;
      final lines = InkLines.set(ink, width: 330, size: 1.4, labels: const ['say', '', 'God', 'one']);
      expect(lines.labels.length, 3);
      expect(lines.lineOf.toSet(), {0});
    });
  });

  group('player', () {
    test('asks again when the last recording is still being let go', () async {
      var tries = 0, resets = 0;
      Future<void> busy() async {
        if (++tries < 2) throw PlatformException(code: 'abort', message: 'Loading interrupted');
      }

      expect(await openRecording(busy, reset: () async => resets++, wanted: () => true), isTrue);
      expect((tries, resets), (2, 1));

      // Another ayah was chosen meanwhile, so this one is dropped quietly.
      tries = 0;
      expect(await openRecording(busy, reset: () async => resets++, wanted: () => false), isFalse);
      expect(tries, 1);

      // One that never opens is reported, not tried for ever.
      tries = 0;
      Future<void> broken() async {
        tries++;
        throw PlatformException(code: 'gone');
      }

      await expectLater(
        openRecording(broken, reset: () async {}, wanted: () => true),
        throwsA(isA<PlatformException>()),
      );
      expect(tries, 3);
    });

    test('a surah ends at its end, and hands back to the page', () async {
      SharedPreferences.setMockInitialValues({'quran-page': 50});
      final box = ProviderContainer(overrides: [
        localStorageServiceProvider.overrideWithValue(await LocalStorageService.create()),
      ]);
      addTearDown(box.dispose);
      final text = await box.read(surahTextProvider(112).future);
      expect(text.length, 4);
      final player = box.read(audioPlayerProvider.notifier);
      final page = box.read(quranPageProvider).currentPage;
      final ofPage = [for (final a in text.queue.take(2)) a];

      player.useSurah(text.queue, text.pageOfKey);
      // The open page reports its ayahs while the surah plays.
      player.setAyahs(ofPage);
      player.setHighlightVerse('112:2');
      expect(box.read(audioPlayerProvider).currentAyahIndex, 1);
      player.nextAyah();
      expect(box.read(audioPlayerProvider).currentVerseKey, '112:3');
      player.nextAyah();
      expect(box.read(audioPlayerProvider).currentVerseKey, '112:4');
      player.nextAyah();
      expect(box.read(audioPlayerProvider).currentVerseKey, '112:4');
      expect(box.read(quranPageProvider).currentPage, page);

      player.leaveSurah();
      player.setHighlightVerse('112:2');
      player.nextAyah();
      expect(box.read(quranPageProvider).currentPage, isNot(page));
      // There is no sound here. Let the last try at it fail before leaving.
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
  });

  group('screen', () {
    late LocalStorageService local;

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    Future<ProviderContainer> show(WidgetTester tester, Widget home,
        {Map<String, Object> saved = const {}, double text = 1, Size size = const Size(390, 844)}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // Malayalam word meanings come with the app, so no network is needed.
      SharedPreferences.setMockInitialValues({'quran-language': 'ml', ...saved});
      local = await LocalStorageService.create();
      await tester.pumpWidget(ProviderScope(
        overrides: [localStorageServiceProvider.overrideWithValue(local)],
        child: MaterialApp(
          theme: AppTheme.getTheme(AppThemeMode.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
            child: child!,
          ),
          home: home,
        ),
      ));
      await settle(tester);
      expect(tester.takeException(), isNull);
      return ProviderScope.containerOf(tester.element(find.byWidget(home)));
    }

    testWidgets('a surah in the list opens on its own, a juz in the mushaf', (tester) async {
      final box = await show(tester, const Scaffold(body: ExploreScreen()));
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await settle(tester);
      await tester.tap(find.text('Al-Baqarah'));
      await settle(tester);
      expect(find.byType(SurahScreen), findsOneWidget);
      expect(find.text('286 ayahs  ·  Madinah  ·  Juz 1'), findsOneWidget);
      expect(box.read(appTabProvider), AppTab.practice);

      await tester.tap(find.byTooltip('Back'));
      await settle(tester);
      expect(find.byType(SurahScreen), findsNothing);
      await tester.tap(find.text('Juz').first);
      await settle(tester);
      await tester.tap(find.text('Page 22'));
      await settle(tester);
      expect(box.read(appTabProvider), AppTab.mushaf);
      expect(box.read(quranPageProvider).currentPage, 22);
    });

    testWidgets('any ayah of the longest surah opens at once, and its place is kept', (tester) async {
      await show(tester, const SurahScreen(surah: 2, ayah: 255));
      expect(find.text('Ayah 255  ·  Page 42'), findsOneWidget);
      expect(find.byType(AyahInkView).evaluate().length, lessThan(12));

      // Down the thread to the last ayah.
      final thread = find.bySemanticsLabel('Ayah');
      final at = tester.getRect(thread);
      await tester.dragFrom(Offset(at.right - 9, at.center.dy), Offset(0, at.height));
      await settle(tester);
      expect(find.text('Ayah 286  ·  Page 49'), findsOneWidget);
      await tester.dragFrom(Offset(at.right - 9, at.bottom - 2), Offset(0, -at.height / 2));
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      final kept = local.prefs.getString('quran-surah-places')!;
      expect(RegExp(r'"2":1[34]\d').hasMatch(kept), isTrue, reason: kept);
    });

    testWidgets('opened at an ayah from another screen, it listens from that ayah', (tester) async {
      await show(tester, const Scaffold(body: Text('before')));
      SurahScreen.open(tester.element(find.text('before')), 2, ayah: 4);
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('Ayah 4  ·'), findsOneWidget);
      expect(find.text('Listen from ayah 4'), findsOneWidget);
    });

    testWidgets('a surah only looked into keeps its place', (tester) async {
      await show(tester, const SurahScreen(surah: 18), saved: {'quran-surah-places': '{"18":45}'});
      await tester.tap(find.text('Go on from ayah 45'));
      await settle(tester);
      expect(find.textContaining('Ayah 45  ·'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      await show(tester, const SurahScreen(surah: 18), saved: {'quran-surah-places': '{"18":45}'});
      await tester.pump(const Duration(seconds: 1));
      expect(local.prefs.getString('quran-surah-places'), '{"18":45}');
    });

    testWidgets('a tapped word shows its meaning, the ring opens the menu', (tester) async {
      await show(tester, const SurahScreen(surah: 112, ayah: 1), saved: {'quran-surah-view': 'arabic'});
      final ayah = find.byType(AyahInkView).first;
      final box = tester.getRect(ayah);
      await tester.tapAt(Offset(box.right - 8, box.top + 30));
      await settle(tester);
      expect(find.bySemanticsLabel('Hear from this word'), findsOneWidget);
      await tester.tap(find.byTooltip('More for ayah 1'));
      await settle(tester);
      expect(find.text('Al-Ikhlas, ayah 1'), findsOneWidget);

      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.tap(find.text('Copy'));
      await settle(tester);
      expect(copied.single, contains('(112:1)'));
    });

    testWidgets('reads on into the next surah, and out to the mushaf', (tester) async {
      final box = await show(tester, const SurahScreen(surah: 112, ayah: 4));
      await tester.tap(find.text('Al-Falaq'));
      await settle(tester);
      expect(find.text('The Daybreak'), findsOneWidget);
      await tester.tap(find.text('Page 604'));
      await settle(tester);
      expect(box.read(appTabProvider), AppTab.mushaf);
      expect(box.read(quranPageProvider).currentPage, 604);
    });

    testWidgets('fits a small phone with large text, in every view and while playing', (tester) async {
      for (final view in SurahView.values) {
        final box = await show(tester, const SurahScreen(surah: 113),
            saved: {'quran-surah-view': view.name, 'quran-ar-font-size': 200}, text: 1.6, size: const Size(320, 568));
        box.read(quranPageProvider.notifier).setHighlightWord(const HighlightWord(verseKey: '113:1', wordIndex: 2));
        box.read(audioPlayerProvider.notifier).setHighlightVerse('113:1');
        await settle(tester);
        expect(find.byTooltip('Next ayah'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byTooltip('Reading options'));
        await settle(tester);
        expect(find.text('Reading options'), findsWidgets);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      }
    });
  });
}

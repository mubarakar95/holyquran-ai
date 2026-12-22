import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_easy_native/core/models/qvp_models.dart';
import 'package:quran_easy_native/core/services/local_storage_service.dart';
import 'package:quran_easy_native/core/theme/app_theme.dart';
import 'package:quran_easy_native/providers/app_tab_provider.dart';
import 'package:quran_easy_native/providers/quran_page_provider.dart';
import 'package:quran_easy_native/providers/ribbon_provider.dart';
import 'package:quran_easy_native/providers/service_providers.dart';
import 'package:quran_easy_native/ui/common/aura.dart';
import 'package:quran_easy_native/ui/mushaf/page_dial.dart';
import 'package:quran_easy_native/ui/mushaf/page_fit.dart';
import 'package:quran_easy_native/ui/mushaf/reader_screen.dart';
import 'package:quran_easy_native/ui/shell/app_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

QvpDecodedPage pageOf(int n) =>
    QvpDecoder.decode(File('assets/data/qvp/${'$n'.padLeft(3, '0')}.qvp').readAsBytesSync());

/// The boxes of the surah's band and of the writing, where [fit] puts them.
(Rect, Rect) placed(QvpDecodedPage page, PageFit fit) {
  final inBand = {
    for (final d in page.decorations)
      if (d.decoration == 1)
        for (var i = 0; i < d.nPaths; i++) d.firstPath + i,
  };
  Rect? band, writing;
  for (final (i, path) in page.paths.indexed) {
    final [x0, y0, x1, y1] = path.box;
    final (scale, x, y) = inBand.contains(i) ? (fit.bandScale, fit.bandX, fit.bandY) : (fit.scale, fit.x, fit.y);
    final box = Rect.fromLTRB(x + x0 * scale, y + y0 * scale, x + x1 * scale, y + y1 * scale);
    inBand.contains(i) ? band = band?.expandToInclude(box) ?? box : writing = writing?.expandToInclude(box) ?? box;
  }
  return (band!, writing!);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('page fit', () {
    test('the opening pages are larger, in the middle, and inside the frame', () {
      for (final space in const [Size(330, 524), Size(300, 490), Size(420, 690), Size(500, 400)]) {
        for (final n in [1, 2]) {
          final page = pageOf(n);
          final fit = PageFit.of(page, space);
          final (band, writing) = placed(page, fit);
          expect(fit.scale, greaterThan(fit.bandScale), reason: 'page $n in $space');
          expect(band.bottom, lessThan(writing.top), reason: 'page $n in $space');
          expect(band.top, closeTo(space.height - writing.bottom, 1.5), reason: 'page $n in $space');
          expect(band.top, greaterThan(0));
          expect(writing.left, greaterThan(0));
          expect(writing.right, lessThan(space.width));
        }
      }
    });

    test('every other page is set at one size', () {
      const space = Size(330, 524);
      final size = PageFit.of(pageOf(3), space).scale;
      for (final n in [3, 50, 255, 604]) {
        final fit = PageFit.of(pageOf(n), space);
        expect(fit.closer, isFalse, reason: 'page $n');
        expect(fit.scale, closeTo(size, 0.001), reason: 'page $n');
      }
    });
  });

  Future<ProviderContainer> box([Map<String, Object> saved = const {}]) async {
    SharedPreferences.setMockInitialValues(saved);
    final container = ProviderContainer(
      overrides: [localStorageServiceProvider.overrideWithValue(await LocalStorageService.create())],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('one way of showing the page at a time, whichever came before', () async {
    final pages = (await box()).read(quranPageProvider.notifier);
    for (final from in ReaderView.values) {
      for (final to in ReaderView.values) {
        pages.showAs(from);
        pages.showAs(to);
        // ignore: invalid_use_of_protected_member
        expect(pages.state.view, to, reason: 'from $from');
      }
    }
  });

  test('the ribbon stays where it was laid', () async {
    final first = await box();
    first.read(ribbonProvider.notifier).lay(77);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('quran-ribbon-page'), 77);
    first.read(ribbonProvider.notifier).lay(null);
    expect(prefs.containsKey('quran-ribbon-page'), isFalse);
    expect((await box({'quran-ribbon-page': 9})).read(ribbonProvider), 9);
  });

  group('dial', () {
    Future<(List<int>, List<int?>)> dial(WidgetTester tester, int page) async {
      final went = <int>[];
      final peeked = <int?>[];
      await tester.pumpWidget(MaterialApp(
        home: Center(
          child: SizedBox(
            width: 220,
            height: 60,
            child: PageDial(
              colors: AppColors.fromMode(AppThemeMode.light),
              aura: Aura.sage,
              page: page,
              ribbon: null,
              onPeek: peeked.add,
              onPage: went.add,
            ),
          ),
        ),
      ));
      return (went, peeked);
    }

    testWidgets('turns forward to the right, as the book does, and tells the page', (tester) async {
      final (went, peeked) = await dial(tester, 100);
      await tester.timedDrag(find.byType(PageDial), const Offset(90, 0), const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(went, hasLength(1));
      expect(went.single, greaterThan(100));
      expect(peeked.whereType<int>(), isNotEmpty);
      expect(peeked.last, isNull);
    });

    testWidgets('stops at the first and the last page', (tester) async {
      final (first, _) = await dial(tester, 2);
      await tester.timedDrag(find.byType(PageDial), const Offset(-300, 0), const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(first.last, 1);
      await tester.pumpWidget(const SizedBox());
      final (last, _) = await dial(tester, 603);
      await tester.timedDrag(find.byType(PageDial), const Offset(300, 0), const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(last.last, 604);
    });
  });

  group('the screen', () {
    Future<ProviderContainer> open(
      WidgetTester tester, {
      Size size = const Size(402, 874),
      double text = 1,
      bool two = false,
    }) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1
        ..padding = const FakeViewPadding(top: 47, bottom: 34)
        ..viewPadding = const FakeViewPadding(top: 47, bottom: 34);
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('flutter_tts'), (_) async => 1);
      final support = Directory.systemTemp.createTempSync('mushaf_screen');
      addTearDown(() => support.deleteSync(recursive: true));
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => support.path);
      SharedPreferences.setMockInitialValues({'quran-welcomed': true, 'quran-language': 'en'});
      final local = (await tester.runAsync(LocalStorageService.create))!;
      await tester.pumpWidget(ProviderScope(
        overrides: [localStorageServiceProvider.overrideWithValue(local)],
        child: MaterialApp(theme: AppTheme.getTheme(AppThemeMode.light), home: const AppShell()),
      ));
      final container = ProviderScope.containerOf(tester.element(find.byType(AppShell)));
      if (two) container.read(quranPageProvider.notifier).toggleTwoPageMode();
      container.read(quranPageProvider.notifier).goToPage(3);
      container.read(appTabProvider.notifier).state = AppTab.mushaf;
      for (var i = 0; i < 14; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
        await tester.pump(const Duration(milliseconds: 120));
      }
      return container;
    }

    for (final (name, size, text, two) in [
      ('a phone', const Size(402, 874), 1.0, false),
      ('a small phone', const Size(320, 568), 1.0, false),
      ('large text', const Size(375, 667), 2.0, false),
      ('a tablet, two pages', const Size(1180, 820), 1.0, true),
    ]) {
      testWidgets('fits on $name, in every view', (tester) async {
        final container = await open(tester, size: size, text: text, two: two);
        expect(find.byType(ReaderScreen), findsOneWidget);
        for (final view in ReaderView.values) {
          container.read(quranPageProvider.notifier).showAs(view);
          for (final hidden in [true, false]) {
            container.read(quranPageProvider.notifier).setFullScreen(hidden);
            await tester.pump(const Duration(milliseconds: 400));
            await tester.pump(const Duration(milliseconds: 400));
            expect(tester.takeException(), isNull, reason: '$view, bars hidden: $hidden');
          }
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }

    testWidgets('nothing keeps moving over a page at rest', (tester) async {
      final container = await open(tester);
      container.read(quranPageProvider.notifier).setFullScreen(true);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('the ribbon button lays the ribbon in the open page and takes it out', (tester) async {
      final container = await open(tester);
      await tester.tap(find.byTooltip('Lay the ribbon here'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(container.read(ribbonProvider), 3);
      await tester.tap(find.byTooltip('Take the ribbon out'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(container.read(ribbonProvider), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  });
}

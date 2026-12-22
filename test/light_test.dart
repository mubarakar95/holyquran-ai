import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_easy_native/core/services/local_storage_service.dart';
import 'package:quran_easy_native/core/theme/app_theme.dart';
import 'package:quran_easy_native/providers/app_tab_provider.dart';
import 'package:quran_easy_native/providers/service_providers.dart';
import 'package:quran_easy_native/ui/common/aura.dart';
import 'package:quran_easy_native/ui/common/deck.dart';
import 'package:quran_easy_native/ui/common/light.dart';
import 'package:quran_easy_native/ui/common/motion.dart';
import 'package:quran_easy_native/ui/practice/practice_screen.dart';
import 'package:quran_easy_native/ui/shell/floating_tab_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The rest of the tests hold the light still. These run it.
void main() {
  setUp(() => Ambient.still = false);
  tearDown(() => Ambient.still = true);

  Future<void> run(WidgetTester tester, [int frames = 60]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 32));
    }
  }

  testWidgets('the hifz home draws with its shaders, and stops its clock when it goes', (tester) async {
    await tester.runAsync(Light.load);
    expect(Light.sky, isNotNull);
    expect(Light.aura, isNotNull);
    addTearDown(() => Light.sky = Light.aura = null);

    SharedPreferences.setMockInitialValues({});
    final local = await LocalStorageService.create();
    await tester.pumpWidget(ProviderScope(
      overrides: [localStorageServiceProvider.overrideWithValue(local)],
      child: MaterialApp(
        theme: AppTheme.getTheme(AppThemeMode.light),
        home: const Scaffold(body: PracticeScreen()),
      ),
    ));
    await run(tester);
    expect(tester.takeException(), isNull);
    expect(Ambient.instance.running, isTrue);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(Ambient.instance.running, isFalse);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('a pile turns both ways and round again, and its top card opens', (tester) async {
    final front = <int>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AuraDeck(
          count: 3,
          height: 300,
          semantics: 'Lessons',
          onFront: front.add,
          builder: (context, i) => AuraCard(
            aura: Aura.sage,
            onTap: () => Navigator.of(context).push(OpenRoute<void>(builder: (_) => Text('Opened $i'))),
            child: DeckInk(child: Text('Card $i')),
          ),
        ),
      ),
    ));
    await run(tester, 10);

    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(AuraDeck), const Offset(-420, 0));
      await run(tester);
    }
    expect(front, [1, 2, 0]);
    await tester.drag(find.byType(AuraDeck), const Offset(420, 0));
    await run(tester);
    expect(front.last, 2);

    // A nudge is not a turn.
    await tester.drag(find.byType(AuraDeck), const Offset(-60, 0));
    await run(tester);
    expect(front.last, 2);

    await tester.tap(find.text('Card 2').hitTestable());
    await run(tester);
    expect(find.text('Opened 2').hitTestable(), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await run(tester);
    expect(find.text('Opened 2'), findsNothing);
  });

  testWidgets('a screen reader hears the pile, its place and its button', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AuraDeck(
          count: 3,
          height: 300,
          semantics: 'Lessons',
          builder: (context, i) => AuraCard(aura: Aura.sage, onTap: () {}, child: DeckInk(child: Text('Card $i'))),
        ),
      ),
    ));
    await run(tester, 10);
    expect(find.bySemanticsLabel('Lessons'), findsOneWidget);
    expect(tester.getSemantics(find.bySemanticsLabel('Lessons')).value, '1 of 3');
    expect(tester.getSemantics(find.bySemanticsLabel('Card 0')), isSemantics(isButton: true, hasTapAction: true));
    expect(find.bySemanticsLabel('Card 1'), findsNothing);
    semantics.dispose();
  });

  testWidgets('a finger can be drawn along the tab bar', (tester) async {
    var tab = AppTab.practice;
    await tester.pumpWidget(StatefulBuilder(
      builder: (context, setState) => MaterialApp(
        home: Scaffold(
          bottomNavigationBar: FloatingTabBar(
            colors: AppColors.light,
            tabs: AppTab.values,
            selected: tab,
            onSelected: (next) => setState(() => tab = next),
          ),
        ),
      ),
    ));
    await run(tester, 10);
    await tester.dragFrom(tester.getCenter(find.text('Hifz')), const Offset(900, 0));
    await run(tester);
    expect(tab, AppTab.you);
    expect(find.text('You'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Read'));
    await run(tester);
    expect(tab, AppTab.explore);
  });

  testWidgets('the tab bar holds still over the mushaf', (tester) async {
    Future<void> show(bool still) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          bottomNavigationBar: FloatingTabBar(
            colors: AppColors.light,
            tabs: AppTab.values,
            selected: AppTab.mushaf,
            still: still,
            onSelected: (_) {},
          ),
        ),
      ));
      await run(tester);
    }

    await show(false);
    expect(Ambient.instance.running, isTrue);
    await show(true);
    expect(Ambient.instance.running, isFalse);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('nothing moves on a phone set to reduce motion', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: PageWash(
          colors: AppColors.light,
          child: ListView(
            children: Reveal.all([
              const AuraCard(aura: Aura.sky, child: DotNumber('42', color: Colors.white)),
              const Dial(value: 0.5, size: 80, color: Colors.white, child: Text('5')),
            ]),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(Ambient.instance.running, isFalse);
    expect(tester.binding.transientCallbackCount, 0);
  });
}

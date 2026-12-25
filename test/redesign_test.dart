import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_easy_native/core/models/surah_pages.dart';
import 'package:quran_easy_native/core/services/local_storage_service.dart';
import 'package:quran_easy_native/core/theme/app_theme.dart';
import 'package:quran_easy_native/providers/reading_progress_provider.dart';
import 'package:quran_easy_native/providers/service_providers.dart';
import 'package:quran_easy_native/ui/ask/ask_screen.dart';
import 'package:quran_easy_native/ui/downloads/download_manager_screen.dart';
import 'package:quran_easy_native/ui/explore/explore_screen.dart';
import 'package:quran_easy_native/ui/journey/journey_screen.dart';
import 'package:quran_easy_native/ui/learn/learn_screen.dart';
import 'package:quran_easy_native/ui/mushtabihat/mushtabihat_screen.dart';
import 'package:quran_easy_native/ui/profile/plans_screen.dart';
import 'package:quran_easy_native/ui/onboarding/welcome_screen.dart';
import 'package:quran_easy_native/ui/practice/plan_screen.dart';
import 'package:quran_easy_native/ui/practice/practice_screen.dart';
import 'package:quran_easy_native/ui/settings/language_screen.dart';
import 'package:quran_easy_native/ui/profile/profile_screen.dart';
import 'package:quran_easy_native/ui/shell/floating_tab_bar.dart';
import 'package:quran_easy_native/providers/app_tab_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<LocalStorageService> storage() async {
    SharedPreferences.setMockInitialValues({});
    return LocalStorageService.create();
  }

  group('reading progress', () {
    final today = DateTime(2026, 3, 10, 9);

    ProviderContainer open(LocalStorageService local) {
      final container = ProviderContainer(
        overrides: [localStorageServiceProvider.overrideWithValue(local)],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('counts each page once a day and keeps it', () async {
      final local = await storage();
      final first = open(local);
      first.read(readingProgressProvider.notifier)
        ..markRead(5, today)
        ..markRead(5, today)
        ..markRead(6, today)
        ..setDailyGoal(5);

      expect(first.read(readingProgressProvider).pagesOn(today), 2);
      final reloaded = open(local).read(readingProgressProvider);
      expect(reloaded.pagesOn(today), 2);
      expect(reloaded.dailyGoal, 5);
    });

    test('a streak survives until a whole day is missed', () async {
      final container = open(await storage());
      container.read(readingProgressProvider.notifier)
        ..markRead(1, DateTime(2026, 3, 8))
        ..markRead(2, DateTime(2026, 3, 9));

      expect(container.read(readingProgressProvider).streak(today), 2);
      expect(container.read(readingProgressProvider).streak(DateTime(2026, 3, 11)), 0);
    });
  });

  test('a page is named after the surah it opens with', () {
    expect(surahForPage(1), 1);
    expect(surahForPage(3), 2);
    expect(surahForPage(517), 49);
    expect(surahForPage(604), 112);
    expect(juzForPage(517), 26);
  });

  testWidgets('home, profile and tab bar fit a small phone', (tester) async {
    final local = await storage();
    tester.view.physicalSize = const Size(320 * 2, 568 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    Future<void> show(Widget child) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [localStorageServiceProvider.overrideWithValue(local)],
        child: MaterialApp(
          theme: AppTheme.getTheme(AppThemeMode.dark),
          home: Scaffold(body: child),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    }

    await show(const PracticeScreen());
    expect(find.text('Start lesson'), findsOneWidget);
    await show(const PlanScreen());
    expect(find.text('Start this plan'), findsOneWidget);
    await show(const JourneyScreen());
    expect(find.text('Learning path'), findsOneWidget);
    await show(const LanguageScreen());
    expect(find.text('English'), findsOneWidget);
    await show(const WelcomeScreen());
    expect(find.bySemanticsLabel('HolyQuran AI'), findsOneWidget);
    expect(find.text('Make my plan'), findsOneWidget);
    await show(const ProfileScreen());
    expect(find.text('You'), findsOneWidget);
    await show(const ExploreScreen());
    expect(find.text('Continue'), findsOneWidget);
    await show(const AskScreen());
    expect(find.text('Ask the Quran'), findsOneWidget);
    await show(const PlansScreen());
    await show(const LearnVocabularyScreen());
    await show(const MushtabihatScreen());
    await show(const DownloadManagerScreen());
    await show(FloatingTabBar(
      colors: AppColors.dark,
      tabs: AppTab.values,
      selected: AppTab.mushaf,
      onSelected: (_) {},
    ));
    // Only the chosen tab spells out its name; the rest keep it for screen readers.
    expect(find.text('Mushaf'), findsOneWidget);
    expect(find.bySemanticsLabel('Hifz'), findsOneWidget);
  });

  testWidgets('the hifz home fits large text, and says when nothing is due', (tester) async {
    tester.view.physicalSize = const Size(320 * 2, 568 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    Future<void> show({double text = 1}) async {
      final local = await LocalStorageService.create();
      await tester.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [localStorageServiceProvider.overrideWithValue(local)],
        child: MaterialApp(
          theme: AppTheme.getTheme(AppThemeMode.light),
          home: MediaQuery.withClampedTextScaling(
            minScaleFactor: text,
            maxScaleFactor: text,
            child: const Scaffold(body: PracticeScreen()),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      // Down to the last drill, so that every card is laid out.
      await tester.scrollUntilVisible(find.text('Vocabulary cards'), 300, scrollable: find.byType(Scrollable).first);
      expect(tester.takeException(), isNull);
    }

    SharedPreferences.setMockInitialValues({});
    await show(text: 1.6);

    // No day is set aside for new lessons, and nothing is held yet.
    SharedPreferences.setMockInitialValues({
      'quran-hifz-plan': '{"goal":"juzAmma","number":30,"newPerDay":1,"days":[]}',
    });
    await show();
    await tester.scrollUntilVisible(find.text('Nothing due'), -300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Start lesson'), findsNothing);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/models/qvp_dress.dart';
import 'core/services/local_storage_service.dart';
import 'core/services/supabase_service.dart';
import 'core/theme/app_theme.dart';
import 'providers/service_providers.dart';
import 'providers/settings_provider.dart';
import 'providers/welcome_provider.dart';
import 'ui/common/light.dart';
import 'ui/onboarding/welcome_screen.dart';
import 'ui/recite/recite_host.dart';
import 'ui/shell/app_shell.dart';
import 'ui/shell/demo_frame.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Set system orientations and navigation bar overlays
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Initialize Local Storage
  final localStorage = await LocalStorageService.create();

  // Initialize Supabase client
  try {
    await SupabaseService.initialize();
  } catch (_) {
    // Supabase can initialize offline without blocking app start
  }

  await Light.load();

  // Pre-warm active Quran manuscript ornaments into GPU memory
  // so app launch and the initial page border render 100% instantaneously (0ms) offline
  try {
    await QvpFrameDress.load(localStorage.frameDress);
  } catch (e) {
    debugPrint('Frame pre-warm note: $e');
  }

  runApp(
    ProviderScope(
      overrides: [
        localStorageServiceProvider.overrideWithValue(localStorage),
      ],
      child: const QuranEasyApp(),
    ),
  );
}

final _navigator = GlobalKey<NavigatorState>();

class QuranEasyApp extends ConsumerWidget {
  const QuranEasyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);

    return MaterialApp(
      navigatorKey: _navigator,
      title: 'HolyQuran AI',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.getTheme(settings.theme),
      // The recitation checker's page sits out of sight above the navigator,
      // so it keeps running under any screen pushed over the tabs, such as a
      // Journey lesson. A web view in a covered route is taken off screen.
      builder: (context, child) => Stack(
        children: [
          const Positioned(left: 0, top: 0, child: ReciteHost()),
          if (child != null) Positioned.fill(child: DemoFrame(navigator: _navigator, child: child)),
        ],
      ),
      home: ref.watch(welcomedProvider) ? const AppShell() : const WelcomeScreen(),
    );
  }
}

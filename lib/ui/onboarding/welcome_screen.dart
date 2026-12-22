import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/app_tab_provider.dart';
import '../../providers/journey_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/welcome_provider.dart';
import '../common/app_ui.dart';
import '../practice/plan_screen.dart';
import '../settings/language_screen.dart';

/// Shown once: what the app is for, the reader's language, then a plan.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
    final padding = MediaQuery.paddingOf(context);
    final done = ref.read(welcomedProvider.notifier).finish;

    Widget step(IconData icon, Color tint, String title, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            children: [
              IconTile(icon, tint: tint, size: 44),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: colors.foreground)),
                    Text(text, style: TextStyle(fontSize: 14, height: 1.3, color: colors.muted)),
                  ],
                ),
              ),
            ],
          ),
        );

    return Scaffold(
      backgroundColor: colors.background,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [colors.wash, colors.background],
            stops: const [0, 0.55],
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(20, padding.top + 44, 20, 12),
                children: [
                  Text(
                    'وَرَتِّلِ ٱلْقُرْءَانَ تَرْتِيلًا',
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(fontFamily: 'Amiri', fontSize: 34, height: 1.7, color: colors.accent),
                  ),
                  Text(
                    'Al-Muzzammil 73:4',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: colors.muted),
                  ),
                  const SizedBox(height: 32),
                  Text('Memorise the Quran at your own pace', style: AppText.display(colors.foreground, size: 33)),
                  const SizedBox(height: 26),
                  step(Icons.headphones_rounded, AppTint.fresh, 'Learn',
                      'Listen to a few ayahs, study the words, then read them aloud.'),
                  step(Icons.mic_rounded, AppTint.recent, 'Recite',
                      'Say them from memory. The app hears missed and wrong words.'),
                  step(Icons.replay_rounded, AppTint.older, 'Keep',
                      'Each lesson comes back for review before you forget it.'),
                  const SizedBox(height: 6),
                  AppCard(colors: colors, padding: EdgeInsets.zero, child: const LanguageRow()),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, padding.bottom + 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    onPressed: () async {
                      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PlanScreen()));
                      if (ref.read(journeyProvider).chosenPlan != null) done();
                    },
                    child: const Text('Make my plan'),
                  ),
                  TextButton(
                    onPressed: () {
                      ref.read(appTabProvider.notifier).state = AppTab.explore;
                      done();
                    },
                    child: const Text('Just read for now'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

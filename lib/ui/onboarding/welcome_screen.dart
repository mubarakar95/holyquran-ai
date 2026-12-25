import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/app_tab_provider.dart';
import '../../providers/journey_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/welcome_provider.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../practice/plan_screen.dart';
import '../settings/language_screen.dart';
import '../common/qalam.dart';
import '../common/motion.dart';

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

    return WashScaffold(
      colors: colors,
      body: Column(
        children: [
          Expanded(
            child: FadeFoot(
                child: ListView(
              padding: EdgeInsets.fromLTRB(20, padding.top + 20, 20, 12),
              children: Reveal.all([
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: SvgPicture.asset(
                    'assets/images/logo-${colors.brightness == Brightness.dark ? 'dark' : 'light'}.svg',
                    height: 46,
                    alignment: Alignment.centerLeft,
                    semanticsLabel: 'HolyQuran AI',
                  ),
                ),
                AuraCard(
                  aura: Aura.orchid,
                  core: const AuraInset(44),
                  padding: const EdgeInsets.fromLTRB(36, 48, 36, 44),
                  child: const Column(
                    children: [
                      FittedBox(
                        child: Text(
                          'وَرَتِّلِ ٱلْقُرْءَانَ تَرْتِيلًا',
                          textDirection: TextDirection.rtl,
                          style: TextStyle(fontFamily: 'Amiri', fontSize: 38, height: 1.7, color: Colors.white),
                        ),
                      ),
                      SizedBox(height: 14),
                      Text('Al-Muzzammil 73:4', style: TextStyle(fontSize: 13, color: Colors.white)),
                    ],
                  ),
                ),
                const SizedBox(height: 26),
                Text('Memorise the Quran at your own pace', style: AppText.display(colors.foreground, size: 33)),
                const SizedBox(height: 22),
                step(Qalam.headphones, AppTint.fresh, 'Learn',
                    'Listen to a few ayahs, study the words, then read them aloud.'),
                step(
                    Qalam.mic, AppTint.recent, 'Recite', 'Say them from memory. The app hears missed and wrong words.'),
                step(Qalam.replay, AppTint.older, 'Keep', 'Each lesson comes back for review before you forget it.'),
                const SizedBox(height: 6),
                AppCard(colors: colors, padding: EdgeInsets.zero, child: const LanguageRow()),
              ]),
            )),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, padding.bottom + 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  onPressed: () async {
                    await Navigator.of(context).push(OpenRoute<void>(builder: (_) => const PlanScreen()));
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
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/app_tab_provider.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/settings_provider.dart';
import 'surah_browser.dart';

class ExploreScreen extends ConsumerWidget {
  const ExploreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
    final padding = MediaQuery.paddingOf(context);

    return SurahBrowser(
      padding: EdgeInsets.fromLTRB(20, padding.top + 24, 20, padding.bottom + 24),
      header: [
        Text('Explore', style: AppText.display(colors.foreground, size: 38)),
        const SizedBox(height: 18),
      ],
      onOpenPage: (page) {
        FocusManager.instance.primaryFocus?.unfocus();
        ref.read(quranPageProvider.notifier).goToPage(page);
        ref.read(appTabProvider.notifier).state = AppTab.mushaf;
      },
    );
  }
}

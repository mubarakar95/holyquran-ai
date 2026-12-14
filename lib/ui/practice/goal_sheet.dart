import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/reading_progress_provider.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';

String goalTitle(int pages) => pages == 1 ? 'A page each day' : '$pages pages each day';

Future<void> showGoalSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (context) => Consumer(
      builder: (context, ref, _) {
        final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
        final goal = ref.watch(readingProgressProvider.select((s) => s.dailyGoal));
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Daily goal', style: AppText.display(colors.foreground, size: 26)),
                const SizedBox(height: 6),
                Text('Pages of the mushaf to read each day.', style: TextStyle(color: colors.muted)),
                const SizedBox(height: 18),
                PillSegments<int>(
                  colors: colors,
                  options: const {1: '1', 2: '2', 5: '5', 10: '10', 20: '20'},
                  selected: goal,
                  onSelected: (pages) => ref.read(readingProgressProvider.notifier).setDailyGoal(pages),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

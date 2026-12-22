import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/journey/curriculum.dart';
import '../../core/journey/plan.dart';
import '../../core/models/qcf4_models.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/journey_provider.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';

String planName(HifzPlan plan) => switch (plan.goal) {
      HifzGoal.juzAmma => 'Juz Amma',
      HifzGoal.juz => 'Juz ${plan.number}',
      HifzGoal.surah => SURAH_NAMES[plan.number]?.englishName ?? 'Surah ${plan.number}',
      HifzGoal.wholeFromEnd || HifzGoal.wholeFromStart => 'The whole Quran',
    };

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "14 Mar", with the year once it is another one.
String shortDate(DateTime day, DateTime now) =>
    '${day.day} ${_months[day.month - 1]}${day.year == now.year ? '' : ' ${day.year}'}';

/// Sets what to memorise and how fast. Shows when that would be finished as
/// the choices change; nothing is saved until the button is pressed.
class PlanScreen extends ConsumerStatefulWidget {
  const PlanScreen({super.key});

  @override
  ConsumerState<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends ConsumerState<PlanScreen> {
  late HifzPlan _plan = ref.read(journeyProvider).plan;

  void _set(HifzPlan plan) => setState(() => _plan = plan);

  Future<void> _pick(HifzGoal goal) async {
    if (goal != HifzGoal.juz && goal != HifzGoal.surah) return _set(_plan.copyWith(goal: goal));
    final colors = AppColors.fromMode(ref.read(settingsProvider).theme);
    final juz = goal == HifzGoal.juz;
    final number = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _NumberPicker(
        colors: colors,
        title: juz ? 'Which juz?' : 'Which surah?',
        count: juz ? 30 : 114,
        name: (n) => juz ? 'Juz $n' : SURAH_NAMES[n]!.englishName,
        detail: (n) => juz
            ? 'From ${SURAH_NAMES[juzStarts[n - 1].$1]!.englishName}'
            : '${_lessons(nodesForSurah(n).length)}, juz ${nodesForSurah(n).first.juz}',
      ),
    );
    if (number != null && mounted) _set(_plan.copyWith(goal: goal, number: number));
  }

  static String _lessons(int n) => '$n ${n == 1 ? 'lesson' : 'lessons'}';

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
    final journey = ref.watch(journeyProvider);
    final now = DateTime.now();
    final path = flattenCurriculum(buildCurriculum(_plan));
    final left = path.where((n) => journey.mastery[n.id]?.isNew ?? true).length;
    final finish = _plan.finishDate(left, now);
    final whole = _plan.goal == HifzGoal.wholeFromEnd || _plan.goal == HifzGoal.wholeFromStart;
    final known = [
      for (var s = 1; s <= 114; s++)
        if (journey.knows(s)) s
    ].length;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(title: const Text('Your hifz plan')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 4, AppSpace.gutter, AppSpace.gutter),
              children: [
                _Heading(colors: colors, text: 'What to memorise'),
                BentoRow(
                  children: [
                    _GoalTile(
                      colors: colors,
                      icon: Icons.star_rounded,
                      tint: AppTint.fresh,
                      title: 'Juz Amma',
                      subtitle: 'Short surahs, last first',
                      selected: _plan.goal == HifzGoal.juzAmma,
                      onTap: () => _pick(HifzGoal.juzAmma),
                    ),
                    _GoalTile(
                      colors: colors,
                      icon: Icons.bookmark_rounded,
                      tint: AppTint.older,
                      title: _plan.goal == HifzGoal.surah ? planName(_plan) : 'One surah',
                      subtitle: 'Any of the 114',
                      selected: _plan.goal == HifzGoal.surah,
                      onTap: () => _pick(HifzGoal.surah),
                    ),
                  ],
                ),
                BentoRow(
                  children: [
                    _GoalTile(
                      colors: colors,
                      icon: Icons.pie_chart_rounded,
                      tint: AppTint.recent,
                      title: _plan.goal == HifzGoal.juz ? planName(_plan) : 'One juz',
                      subtitle: 'Any of the 30',
                      selected: _plan.goal == HifzGoal.juz,
                      onTap: () => _pick(HifzGoal.juz),
                    ),
                    _GoalTile(
                      colors: colors,
                      icon: Icons.auto_stories_rounded,
                      tint: AppTint.plum,
                      title: 'Whole Quran',
                      subtitle: 'A juz at a time',
                      selected: whole,
                      onTap: () => whole ? null : _pick(HifzGoal.wholeFromEnd),
                    ),
                  ],
                ),
                if (whole)
                  PillSegments<HifzGoal>(
                    colors: colors,
                    options: const {
                      HifzGoal.wholeFromEnd: 'From juz 30 back',
                      HifzGoal.wholeFromStart: 'From juz 1 on',
                    },
                    selected: _plan.goal,
                    onSelected: _pick,
                  ),
                _Heading(colors: colors, text: 'New lessons a day'),
                PillSegments<int>(
                  colors: colors,
                  options: const {1: '1', 2: '2', 3: '3', 4: '4', 5: '5'},
                  selected: _plan.newPerDay,
                  onSelected: (n) => _set(_plan.copyWith(newPerDay: n)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                  child: Text(
                    'A lesson is a few ayahs, half a page at most. Reviews are added on top.',
                    style: TextStyle(fontSize: 12.5, color: colors.muted),
                  ),
                ),
                _Heading(colors: colors, text: 'Days for new lessons'),
                _DayPicker(colors: colors, days: _plan.days, onChanged: (days) => _set(_plan.copyWith(days: days))),
                const SizedBox(height: AppSpace.section),
                AppCard(
                  colors: colors,
                  padding: EdgeInsets.zero,
                  child: AppRow(
                    colors: colors,
                    icon: Icons.verified_rounded,
                    tint: AppTint.teal,
                    title: 'Already memorised',
                    subtitle: known == 0
                        ? 'Mark surahs you know, to keep them in review'
                        : '$known ${known == 1 ? 'surah' : 'surahs'} held',
                    onTap: () =>
                        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const KnownSurahsScreen())),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(
                AppSpace.gutter, 12, AppSpace.gutter, MediaQuery.paddingOf(context).bottom + AppSpace.gap),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border(top: BorderSide(color: colors.border)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  left == 0
                      ? '${planName(_plan)} is learned'
                      : finish == null
                          ? 'Choose at least one day'
                          : 'Finished around ${shortDate(finish, now)}',
                  style: AppText.title(colors.foreground, size: 18),
                ),
                const SizedBox(height: 1),
                Text(
                  '${_lessons(left)} to learn${path.length == left ? '' : ', ${path.length - left} already learned'}',
                  style: TextStyle(fontSize: 13, color: colors.muted),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: _plan.days.isEmpty
                      ? null
                      : () {
                          ref.read(journeyProvider.notifier).setPlan(_plan);
                          Navigator.of(context).pop();
                        },
                  child: Text(journey.chosenPlan == null ? 'Start this plan' : 'Save plan'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  final AppColors colors;
  final String text;

  const _Heading({required this.colors, required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, AppSpace.gap),
        child: Text(text, style: AppText.title(colors.foreground, size: 16)),
      );
}

class _GoalTile extends StatelessWidget {
  final AppColors colors;
  final IconData icon;
  final Color tint;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _GoalTile({
    required this.colors,
    required this.icon,
    required this.tint,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: Container(
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: selected ? colors.accent : Colors.transparent, width: 2),
        ),
        child: BentoTile(
          colors: colors,
          icon: icon,
          tint: tint,
          title: title,
          subtitle: subtitle,
          corner: selected ? Icon(Icons.check_circle_rounded, color: colors.accent) : null,
          onTap: onTap,
        ),
      ),
    );
  }
}

class _DayPicker extends StatelessWidget {
  final AppColors colors;
  final Set<int> days;
  final ValueChanged<Set<int>> onChanged;

  const _DayPicker({required this.colors, required this.days, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return Row(
      children: [
        for (var d = 1; d <= 7; d++) ...[
          if (d > 1) const SizedBox(width: 5),
          Expanded(
            child: Semantics(
              button: true,
              selected: days.contains(d),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(days.contains(d) ? ({...days}..remove(d)) : {...days, d}),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: days.contains(d) ? colors.accent : colors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.tile),
                    border: Border.all(color: days.contains(d) ? colors.accent : colors.border),
                  ),
                  child: Text(
                    names[d - 1],
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: days.contains(d) ? colors.onAccent : colors.muted,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _NumberPicker extends StatelessWidget {
  final AppColors colors;
  final String title;
  final int count;
  final String Function(int n) name;
  final String Function(int n) detail;

  const _NumberPicker({
    required this.colors,
    required this.title,
    required this.count,
    required this.name,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 6),
            child: Text(title, style: AppText.display(colors.foreground, size: 24)),
          ),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.fromLTRB(6, 0, 6, MediaQuery.paddingOf(context).bottom + 12),
              itemCount: count,
              itemBuilder: (context, i) => ListTile(
                dense: true,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.tile)),
                leading: NumberBadge(colors: colors, number: i + 1),
                title: Text(name(i + 1),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: colors.foreground)),
                subtitle: Text(detail(i + 1), style: TextStyle(fontSize: 12.5, color: colors.muted)),
                onTap: () => Navigator.of(context).pop(i + 1),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Marks surahs learned before using the app, so they are reviewed and not
/// taught again.
class KnownSurahsScreen extends ConsumerWidget {
  const KnownSurahsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
    final journey = ref.watch(journeyProvider);
    final notifier = ref.read(journeyProvider.notifier);
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(title: const Text('Already memorised')),
      body: ListView.builder(
        padding: EdgeInsets.fromLTRB(6, 0, 6, MediaQuery.paddingOf(context).bottom + 12),
        itemCount: 115,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Text(
                'Their first reviews are spread over the next two weeks, a few each day.',
                style: TextStyle(fontSize: 14, color: colors.muted),
              ),
            );
          }
          // Last surahs first: the ones most people know.
          final surah = 115 - i;
          final held = journey.knows(surah);
          // Learned through lessons here, so there is no mark to take back.
          final earned = held && !nodesForSurah(surah).any((n) => journey.mastery[n.id]!.known);
          return CheckboxListTile(
            dense: true,
            value: held,
            activeColor: colors.accent,
            checkColor: colors.onAccent,
            checkboxShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
            secondary: NumberBadge(colors: colors, number: surah),
            title: Text(SURAH_NAMES[surah]!.englishName,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: colors.foreground)),
            subtitle: Text(earned ? 'Learned here' : '${ayahCountOf(surah)} ayahs',
                style: TextStyle(fontSize: 12.5, color: colors.muted)),
            onChanged: earned ? null : (value) => value! ? notifier.markKnown(surah) : notifier.unmarkKnown(surah),
          );
        },
      ),
    );
  }

  static int ayahCountOf(int surah) => nodesForSurah(surah).last.toAyah;
}

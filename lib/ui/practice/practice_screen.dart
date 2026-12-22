import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/journey/curriculum.dart';
import '../../core/journey/training.dart';
import '../../core/models/qcf4_models.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_tab_provider.dart';
import '../../providers/journey_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tajweed_provider.dart';
import '../common/app_ui.dart';
import '../journey/journey_screen.dart';
import '../journey/lesson_screen.dart';
import '../learn/learn_screen.dart';
import '../mushtabihat/mushtabihat_screen.dart';
import '../tajweed/tajweed_screen.dart';
import 'plan_screen.dart';

/// How each strand of hifz is named and marked, everywhere it appears.
extension TrackLook on Track {
  String get title => switch (this) { Track.fresh => 'New', Track.recent => 'Recent', Track.older => 'Older' };

  /// What a hifz teacher calls it.
  String get term => switch (this) { Track.fresh => 'Sabaq', Track.recent => 'Sabqi', Track.older => 'Manzil' };

  IconData get icon => switch (this) {
        Track.fresh => Icons.add_rounded,
        Track.recent => Icons.replay_rounded,
        Track.older => Icons.layers_rounded,
      };

  Color get tint => switch (this) {
        Track.fresh => AppTint.fresh,
        Track.recent => AppTint.recent,
        Track.older => AppTint.older,
      };
}

void _openLesson(BuildContext context, JourneyNode node) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LessonScreen(node: node)));

/// The hifz home: today's training, how the week is going, what is held, and
/// drills to pick from.
class PracticeScreen extends ConsumerWidget {
  const PracticeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
    final journey = ref.watch(journeyProvider);
    final now = DateTime.now();
    final session = journey.today(now);
    final streak = journey.streak(now);
    final weak = journey.weakSpots;
    final finish = journey.finishDate(now);
    void push(Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

    // Drills work on what is being memorised, not on the page being read.
    final node = session.next ??
        journey.allNodes.lastWhere(
          (n) => !(journey.mastery[n.id]?.isNew ?? true),
          orElse: () => journey.allNodes.first,
        );
    void openReader(ReaderTask task) {
      ref.read(readerIntentProvider.notifier).state = (task: task, verseKey: '${node.surah}:${node.fromAyah}');
      ref.read(appTabProvider.notifier).state = AppTab.mushaf;
    }

    return WashScreen(
      colors: colors,
      title: 'My hifz',
      subtitle: '${planName(journey.plan)}, ${journey.nodesStarted} of ${journey.allNodes.length} lessons learned',
      trailing: StatPill(
        colors: colors,
        icon: Icons.local_fire_department_rounded,
        tint: AppTint.recent,
        text: '$streak',
        semantics: '$streak day streak',
      ),
      children: [
        _TodayCard(colors: colors, session: session),
        const SizedBox(height: AppSpace.gap),
        BentoRow(
          children: [
            for (final track in Track.values) _TrackTile(colors: colors, track: track, session: session),
          ],
        ),
        BentoRow(
          flex: const [3, 2],
          children: [
            _WeekCard(colors: colors, journey: journey, now: now),
            BentoTile(
              colors: colors,
              icon: Icons.flag_rounded,
              tint: AppTint.teal,
              title: finish == null ? 'Plan done' : shortDate(finish, now),
              subtitle: finish == null ? 'Choose what is next' : 'Finish at this pace',
              onTap: () => push(const PlanScreen()),
            ),
          ],
        ),
        _PathCard(colors: colors, journey: journey, onTap: () => push(const JourneyScreen())),
        const SizedBox(height: AppSpace.gap),
        _MapCard(colors: colors, journey: journey),
        SectionTitle(colors: colors, title: 'Drills'),
        BentoRow(
          children: [
            BentoTile(
              colors: colors,
              icon: Icons.mic_rounded,
              tint: AppTint.fresh,
              title: 'Recite from memory',
              subtitle: '${node.surahName}, hidden until you say it',
              onTap: () => openReader(ReaderTask.reciteHidden),
            ),
            BentoTile(
              colors: colors,
              icon: Icons.repeat_rounded,
              tint: AppTint.older,
              title: 'Listen and repeat',
              subtitle: '${node.surahName}, ayah by ayah',
              onTap: () => openReader(ReaderTask.listenRepeat),
            ),
          ],
        ),
        BentoRow(
          children: [
            BentoTile(
              colors: colors,
              icon: Icons.healing_rounded,
              tint: AppTint.rose,
              title: 'Weak spots',
              subtitle: weak.isEmpty ? 'Nothing is slipping' : weak.take(2).map((n) => n.title).join(', '),
              corner: weak.isEmpty ? null : _Count(colors: colors, value: weak.length, tint: AppTint.rose),
              onTap: weak.isEmpty ? null : () => _showLessons(context, colors, 'Weak spots', weak),
            ),
            BentoTile(
              colors: colors,
              icon: Icons.compare_arrows_rounded,
              tint: AppTint.plum,
              title: 'Similar ayahs',
              subtitle: 'Tell the look-alikes apart',
              onTap: () => push(const MushtabihatScreen()),
            ),
          ],
        ),
        BentoRow(
          children: [
            BentoTile(
              colors: colors,
              icon: Icons.graphic_eq_rounded,
              tint: AppTint.teal,
              title: 'Tajweed',
              subtitle: ref.watch(tajweedProvider).active ? 'Hints are on' : 'Set up hints for your recitation',
              onTap: () => push(const TajweedScreen()),
            ),
            BentoTile(
              colors: colors,
              icon: Icons.style_rounded,
              tint: AppTint.recent,
              title: 'Vocabulary',
              subtitle: 'Flashcards and quiz',
              onTap: () => push(const LearnVocabularyScreen()),
            ),
          ],
        ),
      ],
    );
  }
}

/// What to do now, and how much of today is done.
class _TodayCard extends StatelessWidget {
  final AppColors colors;
  final DaySession session;

  const _TodayCard({required this.colors, required this.session});

  @override
  Widget build(BuildContext context) {
    final next = session.next;
    final track = session.nextTrack;
    final faint = colors.onHero.withValues(alpha: 0.72);
    return AppCard(
      colors: colors,
      color: colors.hero,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text("Today's training", style: AppText.eyebrow(faint).copyWith(fontSize: 13))),
              Text(
                session.total == 0 ? 'Rest day' : '${session.finished} of ${session.total} done',
                style: AppText.eyebrow(faint).copyWith(fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      next?.title ?? (session.total == 0 ? 'Nothing due' : 'Done for today'),
                      style: AppText.display(colors.onHero, size: 25),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      next == null
                          ? 'What you hold comes back when it is due.'
                          : '${track!.title} lesson, ${next.ayahCount} ${next.ayahCount == 1 ? 'ayah' : 'ayahs'}',
                      style: TextStyle(fontSize: 14, color: faint),
                    ),
                  ],
                ),
              ),
              if (next != null)
                Padding(
                  padding: const EdgeInsets.only(left: AppSpace.pad),
                  child: Text(
                    SURAH_NAMES[next.surah]!.name,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(fontFamily: 'Amiri', fontSize: 28, height: 1.3, color: colors.onHero),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _TodayBar(session: session, empty: colors.onHero.withValues(alpha: 0.16)),
          if (next != null) ...[
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () => _openLesson(context, next),
              child: Text(session.finished == 0 ? 'Start training' : 'Continue training'),
            ),
          ],
        ],
      ),
    );
  }
}

/// One segment for each of today's lessons, filled in its strand's colour.
class _TodayBar extends StatelessWidget {
  final DaySession session;
  final Color empty;

  const _TodayBar({required this.session, required this.empty});

  @override
  Widget build(BuildContext context) {
    final segments = [
      for (final track in Track.values) ...[
        for (var i = 0; i < session.done[track]!; i++) Color.lerp(track.tint, Colors.white, 0.18)!,
        for (var i = 0; i < session.todo[track]!.length; i++) empty,
      ],
    ];
    return Row(
      children: [
        for (var i = 0; i < segments.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: Container(
              height: 8,
              decoration: BoxDecoration(color: segments[i], borderRadius: BorderRadius.circular(4)),
            ),
          ),
        ],
      ],
    );
  }
}

class _TrackTile extends StatelessWidget {
  final AppColors colors;
  final Track track;
  final DaySession session;

  const _TrackTile({required this.colors, required this.track, required this.session});

  @override
  Widget build(BuildContext context) {
    final todo = session.todo[track]!;
    final done = session.done[track]!;
    final (count, note) = todo.isNotEmpty
        ? ('${todo.length}', 'to do')
        : done > 0
            ? ('$done', 'done')
            : ('0', '');
    return AppCard(
      colors: colors,
      onTap: todo.isEmpty
          ? null
          : () => todo.length == 1
              ? _openLesson(context, todo.first)
              : _showLessons(context, colors, '${track.title} lessons', todo),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconTile(done > 0 && todo.isEmpty ? Icons.check_rounded : track.icon, tint: track.tint, size: 30),
              const Spacer(),
              Text(count, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: colors.foreground)),
              const SizedBox(width: 3),
            ],
          ),
          const SizedBox(height: 10),
          Text(track.title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: colors.foreground)),
          Text(
            note.isEmpty ? track.term : '${track.term}, $note',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: colors.muted),
          ),
        ],
      ),
    );
  }
}

/// The last seven days, today at the end.
class _WeekCard extends StatelessWidget {
  final AppColors colors;
  final JourneyState journey;
  final DateTime now;

  const _WeekCard({required this.colors, required this.journey, required this.now});

  @override
  Widget build(BuildContext context) {
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final days = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i, 12)];
    final trained = days.where(journey.trainedOn).length;
    return AppCard(
      colors: colors,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('This week', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: colors.foreground)),
          Text(
            trained == 0 ? 'No training yet' : '$trained of 7 days',
            style: TextStyle(fontSize: 12.5, color: colors.muted),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final day in days)
                Expanded(
                    child: Column(
                  children: [
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      width: double.infinity,
                      height: 22,
                      decoration: BoxDecoration(
                        color: journey.trainedOn(day) ? colors.accent : colors.border.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(7),
                        border: day == days.last ? Border.all(color: colors.accent, width: 1.6) : null,
                      ),
                      child:
                          journey.trainedOn(day) ? Icon(Icons.check_rounded, size: 15, color: colors.onAccent) : null,
                    ),
                    const SizedBox(height: 4),
                    Text(letters[day.weekday - 1], style: AppText.eyebrow(colors.muted)),
                  ],
                )),
            ],
          ),
        ],
      ),
    );
  }
}

class _PathCard extends StatelessWidget {
  final AppColors colors;
  final JourneyState journey;
  final VoidCallback onTap;

  const _PathCard({required this.colors, required this.journey, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final total = journey.allNodes.length;
    return AppCard(
      colors: colors,
      onTap: onTap,
      child: Row(
        children: [
          const IconTile(Icons.route_rounded, tint: AppTint.fresh),
          const SizedBox(width: AppSpace.pad),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Learning path',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: colors.foreground)),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : journey.nodesStarted / total,
                    minHeight: 7,
                    color: colors.accent,
                    backgroundColor: colors.border,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.pad),
          Icon(Icons.chevron_right_rounded, color: colors.muted),
        ],
      ),
    );
  }
}

/// Every juz, filled in by how much of it is held.
class _MapCard extends StatelessWidget {
  final AppColors colors;
  final JourneyState journey;

  const _MapCard({required this.colors, required this.journey});

  @override
  Widget build(BuildContext context) {
    final coverage = juzCoverage(journey.mastery);
    final held = journey.ayahsHeld;
    return AppCard(
      colors: colors,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('The Quran, juz by juz',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: colors.foreground)),
              ),
              Text('$held of 6236 ayahs', style: TextStyle(fontSize: 12.5, color: colors.muted)),
            ],
          ),
          const SizedBox(height: 10),
          for (var row = 0; row < 3; row++)
            Padding(
              padding: EdgeInsets.only(top: row == 0 ? 0 : 4),
              child: Row(
                children: [
                  for (var i = row * 10; i < row * 10 + 10; i++) ...[
                    if (i % 10 > 0) const SizedBox(width: 4),
                    Expanded(child: _JuzCell(colors: colors, juz: i + 1, share: coverage[i])),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _JuzCell extends StatelessWidget {
  final AppColors colors;
  final int juz;
  final double share;

  const _JuzCell({required this.colors, required this.juz, required this.share});

  @override
  Widget build(BuildContext context) {
    // A first lesson should show, however small a part of the juz it is.
    final strength = share == 0 ? 0.0 : 0.25 + 0.75 * share;
    return Semantics(
      label: 'Juz $juz, ${(share * 100).round()} percent',
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              colors.accent.withValues(alpha: strength),
              Color.alphaBlend(colors.border.withValues(alpha: 0.6), colors.surface),
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '$juz',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: strength > 0.55 ? colors.onAccent : colors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  final AppColors colors;
  final int value;
  final Color tint;

  const _Count({required this.colors, required this.value, required this.tint});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: tint.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Text('$value', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: colors.foreground)),
      );
}

/// A list of lessons to pick one from.
void _showLessons(BuildContext context, AppColors colors, String title, List<JourneyNode> nodes) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 10),
              child: Text(title, style: AppText.display(colors.foreground, size: 24)),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, AppSpace.gutter),
                child: AppGroup(
                  colors: colors,
                  children: [
                    for (final node in nodes)
                      AppRow(
                        colors: colors,
                        icon: Icons.menu_book_rounded,
                        title: node.title,
                        subtitle: '${node.ayahCount} ${node.ayahCount == 1 ? 'ayah' : 'ayahs'}, juz ${node.juz}',
                        onTap: () {
                          Navigator.of(sheet).pop();
                          _openLesson(context, node);
                        },
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

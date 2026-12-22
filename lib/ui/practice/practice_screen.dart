import 'dart:math';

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
import '../common/aura.dart';
import '../common/deck.dart';
import '../common/light.dart';
import '../journey/journey_screen.dart';
import '../journey/lesson_screen.dart';
import '../learn/learn_screen.dart';
import '../mushtabihat/mushtabihat_screen.dart';
import '../tajweed/tajweed_screen.dart';
import 'plan_card.dart';
import 'plan_screen.dart';
import 'track_look.dart';
import '../common/qalam.dart';
import '../common/motion.dart';

void _openLesson(BuildContext context, JourneyNode node) =>
    Navigator.of(context).push(OpenRoute<void>(builder: (_) => LessonScreen(node: node)));

/// The hifz home: how much is known by heart, today's lessons to swipe
/// through, how the plan is going, and drills to pick from.
class PracticeScreen extends ConsumerStatefulWidget {
  const PracticeScreen({super.key});

  @override
  ConsumerState<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends ConsumerState<PracticeScreen> {
  /// The page takes the light of the lesson on top of the pile.
  Aura? _light;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
    final journey = ref.watch(journeyProvider);
    final now = DateTime.now();
    final session = journey.today(now);
    final streak = journey.streak(now);
    final weak = journey.weakSpots;
    final coverage = juzCoverage(journey.mastery);
    final trained = [
      for (var ago = 0; ago < 7; ago++) journey.trainedOn(DateTime(now.year, now.month, now.day - ago, 12)),
    ].where((did) => did).length;
    final padding = MediaQuery.paddingOf(context);
    void push(Widget screen) => Navigator.of(context).push(OpenRoute<void>(builder: (_) => screen));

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

    Widget inset(Widget child) =>
        Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter), child: child);

    final lessons = [
      for (final track in Track.values)
        for (final node in session.todo[track]!) (track, node),
    ];

    return PageWash(
      colors: colors,
      aura: _light ?? lessons.firstOrNull?.$1.aura ?? Aura.sage,
      shade: true,
      child: ListView(
        // Bottom padding clears the floating tab bar.
        padding: EdgeInsets.fromLTRB(0, padding.top + 10, 0, padding.bottom + 20),
        children: Reveal.all([
          inset(_DayRow(colors: colors, journey: journey, now: now, onPlan: () => push(const PlanScreen()))),
          _Reading(colors: colors, held: journey.ayahsHeld, session: session),
          inset(
            _TodayDeck(
              key: ValueKey(session.next?.id),
              colors: colors,
              journey: journey,
              session: session,
              lessons: lessons,
              onLight: (aura) => setState(() => _light = aura),
            ),
          ),
          const SizedBox(height: AppSpace.gap),
          inset(PlanCard(journey: journey, now: now, onTap: () => push(const PlanScreen()))),
          const SizedBox(height: AppSpace.gap),
          inset(
            BentoRow(
              children: [
                _GaugeTile(
                  aura: Aura.sage,
                  title: 'In a row',
                  value: '$streak',
                  unit: streak == 1 ? 'day' : 'days',
                  gauge: Semantics(
                    label: '$trained of the last 7 days',
                    child: HeatLine(value: trained / 7),
                  ),
                ),
                _GaugeTile(
                  aura: Aura.orchid,
                  title: 'Weak spots',
                  value: '${weak.length}',
                  unit: weak.length == 1 ? 'lesson' : 'lessons',
                  gauge: _WeakDots(journey: journey),
                  onTap: weak.isEmpty ? null : () => _showLessons(context, colors, 'Weak spots', weak),
                ),
              ],
            ),
          ),
          inset(
            BentoRow(
              children: [
                _GaugeTile(
                  aura: Aura.sky,
                  title: 'Juz begun',
                  value: '${coverage.where((share) => share > 0).length}',
                  unit: 'of 30',
                  gauge: Semantics(
                    label: [
                      for (final (i, share) in coverage.indexed)
                        if (share > 0) 'Juz ${i + 1}, ${max(1, (share * 100).round())} percent',
                    ].join('. '),
                    child: BarLine(shares: coverage, at: node.juz - 1),
                  ),
                ),
                _GaugeTile(
                  aura: Aura.spark,
                  core: const AuraCore(at: Alignment(0.5, -0.04), width: 0.36, height: 0.26),
                  title: 'Learning path',
                  value: grouped(min(journey.nodesStarted + 1, journey.allNodes.length)),
                  unit: 'of ${grouped(journey.allNodes.length)}',
                  gauge: const Align(
                      alignment: Alignment.centerRight, child: AuraKnob(Qalam.arrowRight, aura: Aura.spark)),
                  onTap: () => push(const JourneyScreen()),
                ),
              ],
            ),
          ),
          inset(SectionTitle(colors: colors, title: 'Drills')),
          inset(_ReciteCard(surah: node.surahName, onTap: () => openReader(ReaderTask.reciteHidden))),
          const SizedBox(height: AppSpace.gap),
          inset(
            BentoRow(
              children: [
                _DrillCapsule(
                  aura: Aura.sky,
                  icon: Qalam.repeat,
                  title: 'Listen and repeat',
                  onTap: () => openReader(ReaderTask.listenRepeat),
                ),
                _DrillCapsule(
                  aura: Aura.orchid,
                  icon: Qalam.compare,
                  title: 'Similar ayahs',
                  onTap: () => push(const MushtabihatScreen()),
                ),
              ],
            ),
          ),
          inset(
            BentoRow(
              children: [
                _DrillCapsule(
                  aura: Aura.clay,
                  icon: Qalam.wave,
                  title: ref.watch(tajweedProvider).active ? 'Tajweed, on' : 'Tajweed',
                  onTap: () => push(const TajweedScreen()),
                ),
                _DrillCapsule(
                  aura: Aura.sage,
                  icon: Qalam.cards,
                  title: 'Vocabulary cards',
                  onTap: () => push(const LearnVocabularyScreen()),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

/// The last seven days, today at the end, and the way to the plan.
class _DayRow extends StatelessWidget {
  final AppColors colors;
  final JourneyState journey;
  final DateTime now;
  final VoidCallback onPlan;

  const _DayRow({required this.colors, required this.journey, required this.now, required this.onPlan});

  @override
  Widget build(BuildContext context) {
    const names = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    return Row(
      children: [
        IconButton(
          tooltip: 'Change your plan',
          onPressed: onPlan,
          style: IconButton.styleFrom(
            backgroundColor: colors.surface.withValues(alpha: colors.isDark ? 0.5 : 0.7),
            fixedSize: const Size.square(44),
          ),
          icon: Icon(Qalam.calendar, size: 20, color: colors.foreground),
        ),
        const SizedBox(width: 6),
        for (var ago = 6; ago >= 0; ago--)
          Expanded(child: _day(names, DateTime(now.year, now.month, now.day - ago, 12), today: ago == 0)),
      ],
    );
  }

  Widget _day(List<String> names, DateTime day, {required bool today}) {
    final name = names[day.weekday - 1];
    final trained = journey.trainedOn(day);
    return Semantics(
      label: '${today ? 'Today' : name}, ${trained ? 'trained' : 'no training'}',
      excludeSemantics: true,
      child: Center(
        child: Container(
          width: 38,
          height: 38,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: today ? colors.pill : (trained ? Aura.orchid.edge : null),
            border: trained
                ? Border.all(color: Aura.orchid.mid, width: 2)
                : (today ? null : Border.all(color: colors.muted.withValues(alpha: 0.4))),
          ),
          child: Text(
            name[0],
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: today ? colors.onPill : (trained ? Aura.ink : colors.muted),
            ),
          ),
        ),
      ),
    );
  }
}

/// The one figure that matters, large and in dots, over the day's wave.
class _Reading extends StatelessWidget {
  final AppColors colors;
  final int held;
  final DaySession session;

  const _Reading({required this.colors, required this.held, required this.session});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 12),
      child: Column(
        children: [
          Text('My hifz', style: AppText.display(colors.foreground, size: 21)),
          const SizedBox(height: 14),
          DotNumber(grouped(held), color: colors.foreground, height: 62),
          const SizedBox(height: 12),
          Text(
            held == 1 ? 'ayah by heart' : 'ayahs by heart',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: colors.foreground),
          ),
          const SizedBox(height: 6),
          WaveLine(
            value: session.progress,
            color: colors.foreground,
            waves: [Aura.orchid.mid, Aura.clay.mid.withValues(alpha: 0.55)],
          ),
          Text(
            session.total == 0 ? 'Nothing due today' : '${session.finished} of ${session.total} done today',
            style: TextStyle(fontSize: 13, color: colors.muted),
          ),
        ],
      ),
    );
  }
}

/// The space between a lesson card and what is set in it.
const _lessonPad = 12.0;

typedef _Lesson = (Track, JourneyNode);

/// Today's lessons in a pile, the one to do now on top.
class _TodayDeck extends StatefulWidget {
  final AppColors colors;
  final JourneyState journey;
  final DaySession session;
  final List<_Lesson> lessons;
  final ValueChanged<Aura> onLight;

  const _TodayDeck({
    super.key,
    required this.colors,
    required this.journey,
    required this.session,
    required this.lessons,
    required this.onLight,
  });

  @override
  State<_TodayDeck> createState() => _TodayDeckState();
}

class _TodayDeckState extends State<_TodayDeck> {
  final _deck = GlobalKey<AuraDeckState>();
  int _front = 0;

  @override
  Widget build(BuildContext context) {
    final lessons = widget.lessons;
    // Tall enough for larger text settings.
    final scale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 1.6);
    return Column(
      children: [
        AuraDeck(
          key: _deck,
          count: max(1, lessons.length),
          height: 374 * scale,
          semantics: "Today's lessons",
          onFront: (i) {
            setState(() => _front = i);
            if (lessons.isNotEmpty) widget.onLight(lessons[i].$1.aura);
          },
          builder: (context, i) => lessons.isEmpty
              ? _RestCard(session: widget.session)
              : _LessonCard(journey: widget.journey, track: lessons[i].$1, node: lessons[i].$2),
        ),
        if (lessons.length > 1)
          DeckBeads(
            colours: [for (final (track, _) in lessons) track.aura.mid],
            front: _front,
            idle: widget.colors.foreground.withValues(alpha: 0.22),
            onTurn: (step) => _deck.currentState?.turn(step),
          ),
      ],
    );
  }
}

const _onAura = TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: Aura.ink);

class _LessonCard extends StatelessWidget {
  final JourneyState journey;
  final Track track;
  final JourneyNode node;

  const _LessonCard({required this.journey, required this.track, required this.node});

  @override
  Widget build(BuildContext context) {
    final aura = track.aura;
    final level = journey.mastery[node.id]?.level ?? 0;
    return AuraCard(
      aura: aura,
      clear: false,
      core: const AuraCore(at: Alignment(0, -0.38), width: 0.56, height: 0.27),
      padding: const EdgeInsets.all(_lessonPad),
      onTap: () => _openLesson(context, node),
      child: DeckInk(
          child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 4, 0),
            child: Row(
              children: [
                Expanded(
                  // Long names shrink rather than lose their ayah numbers.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(node.title, style: AppText.display(Aura.ink, size: 23)),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Align(alignment: Alignment.centerRight, heightFactor: 1, child: _TrackSwitch(track: track)),
                ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: FittedBox(
                    child: Text(
                      SURAH_NAMES[node.surah]!.name,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(fontFamily: 'Amiri', fontSize: 60, height: 1.5, color: Colors.white),
                    ),
                  ),
                ),
                Text(
                  'Juz ${node.juz}',
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Colors.white),
                ),
                const SizedBox(height: 10),
                FractionallySizedBox(widthFactor: 0.72, child: _JuzRuler(juz: node.juz)),
              ],
            ),
          ),
          GlassPlate(
            radius: AppRadius.inside(AppRadius.card, _lessonPad),
            padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
            child: Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(node.ayahCount == 1 ? 'ayah' : 'ayahs', style: _onAura),
                    const SizedBox(height: 6),
                    DotNumber('${node.ayahCount}', color: Aura.ink, height: 26),
                  ],
                ),
                const SizedBox(width: 22),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Fact(color: Colors.white, text: '${node.wordCount} words'),
                      const SizedBox(height: 8),
                      _Fact(color: aura.mid, text: level == 0 ? 'Not learned yet' : 'Strength $level of 5'),
                    ],
                  ),
                ),
                ExcludeSemantics(
                  child: Dial(
                    value: level / 5,
                    size: 68,
                    color: Aura.ink,
                    child: Text(
                      '$level',
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Aura.ink),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          AuraButton(
            aura: aura,
            wide: true,
            label: track == Track.fresh ? 'Start lesson' : 'Start review',
            icon: track.icon,
            onPressed: () => _openLesson(context, node),
          ),
        ],
      )),
    );
  }
}

/// Which strand a lesson belongs to, drawn like a switch.
class _TrackSwitch extends StatelessWidget {
  final Track track;
  const _TrackSwitch({required this.track});

  @override
  Widget build(BuildContext context) => GlassPlate(
        radius: AppRadius.pill,
        padding: const EdgeInsets.fromLTRB(13, 5, 5, 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                '${track.title}, ${track.term}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Aura.ink),
              ),
            ),
            const SizedBox(width: 9),
            AuraKnob(track.icon, size: 26, aura: track.aura),
          ],
        ),
      );
}

/// Where in the thirty juz a lesson lies.
class _JuzRuler extends StatelessWidget {
  final int juz;
  const _JuzRuler({required this.juz});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 26,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 1; i <= 30; i++)
              Container(
                width: i == juz ? 3 : 1.3,
                height: i == juz ? 26 : 14,
                decoration: BoxDecoration(
                  color: i == juz ? Aura.needle : Colors.white.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
          ],
        ),
      );
}

class _Fact extends StatelessWidget {
  final Color color;
  final String text;
  const _Fact({required this.color, required this.text});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(width: 16, height: 16, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 9),
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: _onAura)),
        ],
      );
}

class _RestCard extends StatelessWidget {
  final DaySession session;

  const _RestCard({required this.session});

  @override
  Widget build(BuildContext context) {
    final rest = session.total == 0;
    return AuraCard(
      aura: Aura.sage,
      clear: false,
      core: const AuraCore(at: Alignment(0, -0.25), width: 0.36, height: 0.26),
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: Dial(
                value: rest ? 0 : 1,
                size: 170,
                color: Colors.white,
                child: Icon(rest ? Qalam.moon : Qalam.check, size: 42, color: Aura.ink),
              ),
            ),
          ),
          Text(rest ? 'Nothing due' : 'Done for today', style: AppText.display(Aura.ink, size: 27)),
          const SizedBox(height: 6),
          const Text('What you hold comes back when it is due.', textAlign: TextAlign.center, style: _onAura),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// One measure: its name, a gauge over the glow, and the figure.
class _GaugeTile extends StatelessWidget {
  final Aura aura;
  final AuraCore core;
  final String title;
  final String value;
  final String unit;
  final Widget gauge;
  final VoidCallback? onTap;

  const _GaugeTile({
    required this.aura,
    this.core = const AuraCore(at: Alignment(0, -0.04), width: 0.7, height: 0.2),
    required this.title,
    required this.value,
    required this.unit,
    required this.gauge,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AuraCard(
      aura: aura,
      core: core,
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 12),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: _onAura),
          SizedBox(height: 66, child: Center(child: gauge)),
          Text.rich(
            TextSpan(
              text: value,
              style: AppText.display(Aura.ink, size: 27),
              children: [TextSpan(text: '  $unit', style: _onAura.copyWith(letterSpacing: 0))],
            ),
          ),
        ],
      ),
    );
  }
}

/// The lessons learned last, the weak ones marked.
class _WeakDots extends StatelessWidget {
  static const _most = 11;
  final JourneyState journey;
  const _WeakDots({required this.journey});

  @override
  Widget build(BuildContext context) {
    final learned = [
      for (final entry in journey.mastery.entries)
        if (!entry.value.isNew) entry.value.isWeak,
    ]..sort((a, b) => a == b ? 0 : (a ? -1 : 1));
    final shown = learned.take(_most).toList();
    return ExcludeSemantics(
      child: DotLine(
        count: max(7, shown.length),
        marked: {
          for (final (i, weak) in shown.indexed)
            if (weak) i,
        },
      ),
    );
  }
}

/// The main drill: the page hides, and the reader says it.
class _ReciteCard extends StatelessWidget {
  final String surah;
  final VoidCallback onTap;

  const _ReciteCard({required this.surah, required this.onTap});

  @override
  Widget build(BuildContext context) => AuraCard(
        aura: Aura.sage,
        core: const AuraCore(at: Alignment(0.62, 0), width: 0.2, height: 0.42),
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Recite from memory', style: AppText.display(Aura.ink, size: 22)),
                  const SizedBox(height: 6),
                  Text('$surah stays hidden until you say it', style: _onAura.copyWith(fontSize: 13.5)),
                ],
              ),
            ),
            const SizedBox(width: 26),
            const Dial(
              value: 0,
              size: 116,
              color: Colors.white,
              child: QalamIcon(Qalam.mic, size: 32, color: Aura.ink, nuqta: Color(0xFF189A78)),
            ),
          ],
        ),
      );
}

class _DrillCapsule extends StatelessWidget {
  final Aura aura;
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _DrillCapsule({required this.aura, required this.icon, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) => AuraCard(
        aura: aura,
        core: const AuraCore(at: Alignment(0.72, 0), width: 0.14, height: 0.24),
        radius: AppRadius.pill,
        padding: const EdgeInsets.fromLTRB(20, 11, 11, 11),
        onTap: onTap,
        child: Row(
          children: [
            Expanded(child: Text(title, style: _onAura.copyWith(fontWeight: FontWeight.w600, height: 1.2))),
            const SizedBox(width: 10),
            AuraKnob(icon, aura: aura),
          ],
        ),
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
                        icon: Qalam.mushaf,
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

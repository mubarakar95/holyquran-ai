import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/journey_provider.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import 'plan_screen.dart';

/// The plan, when it would be finished, and how far along it is. Opens the
/// plan to change it.
class PlanCard extends StatelessWidget {
  final JourneyState journey;
  final DateTime now;
  final VoidCallback onTap;

  const PlanCard({super.key, required this.journey, required this.now, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final finish = journey.finishDate(now);
    final total = journey.allNodes.length;
    const small = TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: Aura.ink);
    return SunsetCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(planName(journey.plan), style: small),
                const SizedBox(height: 26),
                Text(
                  finish == null ? 'Plan done' : shortDate(finish, now),
                  style: AppText.display(Aura.ink, size: 25),
                ),
                Text(
                  finish == null ? 'Choose what is next' : 'Finish date at this pace',
                  style: small.copyWith(fontSize: 13),
                ),
              ],
            ),
          ),
          Semantics(
            label: '${journey.nodesStarted} of $total lessons learned',
            excludeSemantics: true,
            child: DecoratedBox(
              // A shadow for the dots and the line to stand out on.
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [Color(0xFF5A2747), Color(0xE65A2747), Color(0x005A2747)],
                  stops: [0, 0.6, 1],
                ),
              ),
              child: WaveRing(
                value: journey.nodesStarted / total,
                size: 104,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 58,
                      height: 24,
                      child: FittedBox(
                        child: DotNumber(grouped(journey.nodesStarted), color: Colors.white, height: 24),
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'lessons',
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

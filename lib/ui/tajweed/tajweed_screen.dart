import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/tajweed_model.dart';
import '../../core/tajweed/ai_notice.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tajweed_provider.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../common/qalam.dart';
import '../common/motion.dart';

String _megabytes(num bytes) => '${(bytes / 1000000).round()} MB';

/// The AI advisory notice, as the model's licence requires it: the phone's
/// language, the chosen language, English and Arabic first, every other language below.
class AiNoticeView extends ConsumerWidget {
  final AppColors colors;
  final bool showAll;
  const AiNoticeView({super.key, required this.colors, this.showAll = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(aiNoticeProvider).valueOrNull;
    if (all == null) return const SizedBox(height: 80);
    final first = noticesFor(all, [ref.watch(settingsProvider.select((s) => s.language.code)), deviceLanguage]);
    final rest = [
      for (final n in all)
        if (!first.contains(n)) n
    ];

    Widget block(NoticeText n) => Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Column(
            crossAxisAlignment: n.rightToLeft ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Text(
                n.official ? n.language : '${n.language} (this app\'s translation)',
                style: AppText.eyebrow(colors.muted),
              ),
              const SizedBox(height: 4),
              Text(
                n.text,
                textDirection: n.rightToLeft ? TextDirection.rtl : TextDirection.ltr,
                textAlign: n.rightToLeft ? TextAlign.right : TextAlign.left,
                style: TextStyle(fontSize: 15, height: 1.5, color: colors.foreground),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final n in first) block(n),
        if (showAll)
          for (final n in rest) block(n)
        else
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('In ${rest.length} more languages',
                  style: TextStyle(fontSize: 14, color: colors.foreground, fontWeight: FontWeight.w600)),
              children: [for (final n in rest) block(n)],
            ),
          ),
        const SizedBox(height: 10),
        Text('Where versions differ, the Arabic text controls.', style: TextStyle(fontSize: 13, color: colors.muted)),
      ],
    );
  }
}

/// The notice on its own, reachable from the You tab at any time.
class AiNoticeScreen extends ConsumerWidget {
  const AiNoticeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
    return WashScaffold(
      aura: Aura.clay,
      colors: colors,
      appBar: AppBar(scrolledUnderElevation: 0, title: const Text('AI notice')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.paddingOf(context).bottom + 32),
        children: Reveal.all([AiNoticeView(colors: colors, showAll: true)]),
      ),
    );
  }
}

/// Tajweed hints: the notice, the model download and the switch.
class TajweedScreen extends ConsumerWidget {
  const TajweedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
    final state = ref.watch(tajweedProvider);
    final notifier = ref.read(tajweedProvider.notifier);
    final text = TextStyle(fontSize: 14, height: 1.45, color: colors.foreground);
    final muted = TextStyle(fontSize: 13, height: 1.45, color: colors.muted);

    final Widget action;
    if (!state.noticeAccepted) {
      action = FilledButton(onPressed: notifier.acceptNotice, child: const Text('I understand'));
    } else {
      action = switch (state.model) {
        TajweedModelStatus.checking => const Center(child: CircularProgressIndicator()),
        TajweedModelStatus.missing || TajweedModelStatus.failed => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(state.error!, style: TextStyle(fontSize: 14, color: Colors.redAccent)),
                ),
              FilledButton.icon(
                onPressed: notifier.download,
                icon: const Icon(Qalam.download),
                label: Text('Download the model (${_megabytes(TajweedModel.totalBytes)})'),
              ),
              const SizedBox(height: 6),
              Text('Downloaded once from Hugging Face, then used offline. Wi-Fi is best.', style: muted),
            ],
          ),
        TajweedModelStatus.downloading => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LinearProgressIndicator(
                value: state.progress,
                minHeight: 6,
                color: colors.accent,
                backgroundColor: colors.border,
                borderRadius: BorderRadius.circular(3),
              ),
              const SizedBox(height: 8),
              Text(
                'Downloading… ${_megabytes(state.progress * TajweedModel.totalBytes)} of '
                '${_megabytes(TajweedModel.totalBytes)}',
                style: muted,
              ),
              TextButton(onPressed: notifier.cancelDownload, child: const Text('Cancel')),
            ],
          ),
        TajweedModelStatus.ready => AppGroup(
            colors: colors,
            children: [
              AppRow(
                colors: colors,
                icon: Qalam.wave,
                title: 'Tajweed hints',
                subtitle: state.enabled ? 'On when you recite' : 'Off',
                trailing: Switch(value: state.enabled, onChanged: notifier.setEnabled),
              ),
              AppRow(
                colors: colors,
                icon: Qalam.trash,
                title: 'Remove the model',
                subtitle: 'Frees ${_megabytes(TajweedModel.totalBytes)}',
                onTap: notifier.remove,
              ),
            ],
          ),
      };
    }

    return WashScaffold(
      aura: Aura.clay,
      colors: colors,
      appBar: AppBar(scrolledUnderElevation: 0, title: const Text('Tajweed hints')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.paddingOf(context).bottom + 32),
        children: Reveal.all([
          Text(
            'When you recite, a second model listens to how each letter sounds and points out madd held too '
            'short or long, a missing ghunna or qalqala, ikhfa and idgham not applied, and wrong vowels.',
            style: text,
          ),
          const SizedBox(height: 18),
          AppCard(
            colors: colors,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Icon(Qalam.info, color: colors.accent, size: 20),
                  const SizedBox(width: 8),
                  Text('AI notice',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: colors.foreground)),
                ]),
                AiNoticeView(colors: colors),
              ],
            ),
          ),
          const SizedBox(height: 18),
          action,
          const SizedBox(height: 24),
          Text('About the model', style: AppText.eyebrow(colors.muted)),
          const SizedBox(height: 8),
          Text(
            'Quran Muaalem by obadx (${TajweedModel.repository}), run on this phone. Audio never leaves it. '
            'In its author\'s tests it mishears about 6 in 100 sounds, so treat each hint as something to check '
            'with your teacher, not a verdict.',
            style: muted,
          ),
          const SizedBox(height: 8),
          Text(
            'Expected sounds follow Hafs, at a moderate pace, with 4-count madd for munfasil, muttasil and '
            'aarid, stopping at the end of each ayah. They are worked out with quran-transcript (MIT).',
            style: muted,
          ),
          const SizedBox(height: 8),
          TextButton(
            style: TextButton.styleFrom(alignment: Alignment.centerLeft, padding: EdgeInsets.zero),
            onPressed: () => _showLicence(context, colors),
            child: const Text('Licence: Quran Muaalem License (QML) 1.0'),
          ),
        ]),
      ),
    );
  }

  Future<void> _showLicence(BuildContext context, AppColors colors) async {
    final licence = await rootBundle.loadString('assets/tajweed/LICENSE');
    final notice = await rootBundle.loadString('assets/tajweed/NOTICE');
    if (!context.mounted) return;
    await Navigator.of(context).push(OpenRoute(
      builder: (_) => WashScaffold(
        aura: Aura.clay,
        colors: colors,
        appBar: AppBar(title: const Text('QML 1.0')),
        body: SelectionArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: Reveal.all([
              Text(notice, style: TextStyle(fontSize: 13, height: 1.45, color: colors.foreground)),
              const Divider(height: 40),
              Text(licence, style: TextStyle(fontSize: 12, height: 1.45, color: colors.foreground)),
            ]),
          ),
        ),
      ),
    ));
  }
}

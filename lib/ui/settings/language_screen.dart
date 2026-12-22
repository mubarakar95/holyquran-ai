import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/meaning_language.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../common/qalam.dart';
import '../common/motion.dart';

/// Chooses the language for meanings, translations, translation audio and the
/// questions in lessons.
class LanguageScreen extends ConsumerStatefulWidget {
  const LanguageScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(OpenRoute<void>(builder: (_) => const LanguageScreen()));

  @override
  ConsumerState<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends ConsumerState<LanguageScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final colors = AppColors.fromMode(settings.theme);
    final query = _query.trim().toLowerCase();
    final shown = [
      for (final l in meaningLanguages)
        if (l.name.toLowerCase().contains(query) || l.englishName.toLowerCase().contains(query)) l,
    ];

    return WashScaffold(
      aura: Aura.sky,
      colors: colors,
      appBar: AppBar(title: const Text('Language')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
            AppSpace.gutter, 4, AppSpace.gutter, MediaQuery.paddingOf(context).bottom + AppSpace.gutter),
        children: Reveal.all([
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text(
              'For translations, word meanings and lesson questions. Each surah is fetched once, then works offline.',
              style: TextStyle(fontSize: 14, height: 1.35, color: colors.muted),
            ),
          ),
          TextField(
            onChanged: (value) => setState(() => _query = value),
            decoration: const InputDecoration(
              hintText: 'Find a language',
              prefixIcon: Icon(Qalam.search),
              isDense: true,
            ),
          ),
          const SizedBox(height: AppSpace.gap),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpace.section),
              child: Text('No translation in that language yet.', style: TextStyle(color: colors.muted)),
            )
          else
            AppCard(
              colors: colors,
              padding: const EdgeInsets.all(4),
              child: Column(
                children: [
                  for (final language in shown)
                    _LanguageTile(
                      colors: colors,
                      language: language,
                      selected: language.code == settings.language.code,
                      onTap: () => ref.read(settingsProvider.notifier).setLanguage(language),
                    ),
                ],
              ),
            ),
        ]),
      ),
    );
  }
}

class _LanguageTile extends StatelessWidget {
  final AppColors colors;
  final MeaningLanguage language;
  final bool selected;
  final VoidCallback onTap;

  const _LanguageTile({required this.colors, required this.language, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(AppRadius.inside(AppRadius.card, 4));
    final extras = [
      language.translator,
      if (!language.hasWords) 'word meanings in English',
      if (language.audio != null) 'with audio',
    ];
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? Aura.sky.mid.withValues(alpha: 0.18) : Colors.transparent,
        borderRadius: corners,
        child: InkWell(
          borderRadius: corners,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          text: language.name,
                          children: [
                            if (language.name != language.englishName)
                              TextSpan(
                                text: '  ${language.englishName}',
                                style: TextStyle(fontWeight: FontWeight.w400, color: colors.muted),
                              ),
                          ],
                        ),
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: colors.foreground),
                      ),
                      const SizedBox(height: 1),
                      Text(extras.join(', '), style: TextStyle(fontSize: 12.5, color: colors.muted)),
                    ],
                  ),
                ),
                if (selected) Icon(Qalam.checkCircle, color: colors.foreground),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The chosen language, opening the list. Used wherever settings are shown.
class LanguageRow extends ConsumerWidget {
  const LanguageRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return AppRow(
      colors: AppColors.fromMode(settings.theme),
      icon: Qalam.globe,
      tint: AppTint.older,
      title: 'Language',
      subtitle: '${settings.language.name}, for meanings and translation',
      onTap: () => LanguageScreen.open(context),
    );
  }
}

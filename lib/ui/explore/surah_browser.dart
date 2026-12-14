import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/qcf4_models.dart';
import '../../core/models/quran_types.dart';
import '../../core/models/surah_pages.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';

/// Search, then every surah or juz. A number typed in the search jumps to
/// that page.
class SurahBrowser extends ConsumerStatefulWidget {
  final ValueChanged<int> onOpenPage;
  final List<Widget> header;
  final EdgeInsets padding;
  final ScrollController? controller;

  const SurahBrowser({
    super.key,
    required this.onOpenPage,
    this.header = const [],
    this.padding = const EdgeInsets.all(20),
    this.controller,
  });

  @override
  ConsumerState<SurahBrowser> createState() => _SurahBrowserState();
}

enum _By { surah, juz }

class _SurahBrowserState extends ConsumerState<SurahBrowser> {
  _By _by = _By.surah;
  String _query = '';

  static String _plain(String text) => text.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.fromMode(ref.watch(settingsProvider.select((s) => s.theme)));
    final current = ref.watch(quranPageProvider.select((s) => s.currentPage));
    final query = _plain(_query);
    final page = int.tryParse(_query.trim());
    final surahs = [
      for (var n = 1; n <= 114; n++)
        if (query.isEmpty ||
            '$n' == query ||
            _plain(SURAH_NAMES[n]!.englishName).contains(query) ||
            SURAH_NAMES[n]!.name.contains(_query.trim()))
          n,
    ];
    final currentSurah = surahForPage(current);
    final currentJuz = juzForPage(current);

    final rows = <Widget>[
      ...widget.header,
      TextField(
        onChanged: (value) => setState(() => _query = value),
        textInputAction: TextInputAction.search,
        decoration: const InputDecoration(
          hintText: 'Surah name, number or page',
          prefixIcon: Icon(Icons.search_rounded),
          isDense: true,
        ),
      ),
      const SizedBox(height: 12),
      if (page != null && page >= 1 && page <= TOTAL_PAGES)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            colors: colors,
            padding: EdgeInsets.zero,
            child: AppRow(
              colors: colors,
              icon: Icons.menu_book_rounded,
              title: 'Go to page $page',
              onTap: () => widget.onOpenPage(page),
            ),
          ),
        ),
      PillSegments<_By>(
        colors: colors,
        options: const {_By.surah: 'Surah', _By.juz: 'Juz'},
        selected: _by,
        onSelected: (value) => setState(() => _by = value),
      ),
      const SizedBox(height: 8),
    ];

    final count = _by == _By.surah ? surahs.length : JUZ_DATA.length;

    return ListView.builder(
      controller: widget.controller,
      padding: widget.padding,
      itemCount: rows.length + count,
      itemBuilder: (context, index) {
        if (index < rows.length) return rows[index];
        final i = index - rows.length;
        if (_by == _By.juz) {
          final juz = JUZ_DATA[i];
          return _entry(colors, juz.number, juz.nameEn, 'Page ${juz.startPage}', juz.name,
              juz.number == currentJuz, juz.startPage);
        }
        final n = surahs[i];
        final start = SURAH_PAGE_MAP[n]!;
        return _entry(colors, n, SURAH_NAMES[n]!.englishName, 'Page $start', SURAH_NAMES[n]!.name,
            n == currentSurah, start);
      },
    );
  }

  Widget _entry(AppColors colors, int number, String title, String subtitle, String arabic,
      bool current, int page) {
    return InkWell(
      onTap: () => widget.onOpenPage(page),
      borderRadius: BorderRadius.circular(AppRadius.tile),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: current ? colors.accent : colors.border.withValues(alpha: 0.5),
              ),
              child: Text(
                '$number',
                textScaler: TextScaler.noScaling,
                style: AppText.eyebrow(current ? Colors.white : colors.muted),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: colors.foreground)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(fontSize: 12, color: colors.muted)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(arabic,
                textDirection: TextDirection.rtl,
                style: TextStyle(fontFamily: 'Amiri', fontSize: 19, color: colors.foreground)),
          ],
        ),
      ),
    );
  }
}

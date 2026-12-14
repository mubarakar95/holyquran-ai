import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:vector_graphics/vector_graphics.dart';

import '../../core/models/quran_dressing_catalog.dart';
import '../../core/models/surah_pages.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/settings_provider.dart';
import '../common/app_ui.dart';
import '../mushaf/book_page.dart';
import '../mushaf/mushaf_page_view.dart';

enum _Part { frame, header, marker }

const _defaultStyle = 'mushaf-hafs-adi';

/// A choice that is not one of the manuscript editions.
class _Plain {
  final String id;
  final String title;
  final String description;
  const _Plain(this.id, this.title, this.description);
}

const _plain = {
  _Part.frame: [
    _Plain('minimal', 'Minimalist Gold Rule', 'A double gold rule with small corner accents'),
    _Plain('none', 'Borderless', 'No frame, the most room for the text'),
  ],
  _Part.header: [
    _Plain('classic', 'Plain Calligraphy', 'The surah title as written on the page, without a cartouche'),
  ],
  _Part.marker: [
    _Plain('classic', 'Classic Ring', 'The simple circle from the manuscript page'),
  ],
};

/// Choosing the page frame, surah header and ayah marker, seen on a real page.
class QuranDressingScreen extends ConsumerStatefulWidget {
  final int previewPageNumber;

  const QuranDressingScreen({
    super.key,
    this.previewPageNumber = 1,
  });

  @override
  ConsumerState<QuranDressingScreen> createState() => _QuranDressingScreenState();
}

class _QuranDressingScreenState extends ConsumerState<QuranDressingScreen> {
  _Part _part = _Part.frame;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final prefs = ref.read(settingsProvider.notifier);
    final colors = AppColors.fromMode(settings.theme);
    // The page where the current surah opens, so its header can be seen too.
    final previewPage = SURAH_PAGE_MAP[surahForPage(widget.previewPageNumber)]!;

    final chosen = {
      _Part.frame: QuranDressingCatalog.normalizeFrameId(settings.frameDress),
      _Part.header: settings.surahHeaderDress == 'none'
          ? 'classic'
          : QuranDressingCatalog.normalizeHeaderId(settings.surahHeaderDress),
      _Part.marker: settings.ayahDress == 'none'
          ? 'classic'
          : QuranDressingCatalog.normalizeAyahId(settings.ayahDress),
    };
    final setters = {
      _Part.frame: prefs.setFrameDress,
      _Part.header: prefs.setSurahHeaderDress,
      _Part.marker: prefs.setAyahDress,
    };

    final editions = QuranDressingCatalog.mushafStyles;
    final plain = _plain[_part]!;
    final selected = chosen[_part]!;
    final edition = editions.where((e) => e.id == selected).firstOrNull;
    final about = edition?.description ?? plain.firstWhere((p) => p.id == selected, orElse: () => plain.first).description;
    // Offer to carry one edition across all three.
    final mixed = edition != null && chosen.values.any((id) => id != selected);

    void applyAll() {
      for (final set in setters.values) {
        set(selected);
      }
    }

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: colors.foreground),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('Quran Dressing & Ornaments'),
        ),
        actions: [
          TextButton(
            onPressed: () {
              for (final set in setters.values) {
                set(_defaultStyle);
              }
            },
            child: Text('Reset Default',
                style: TextStyle(color: colors.accent, fontWeight: FontWeight.w700, fontSize: 13)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => Column(
          children: [
            SizedBox(
              height: math.min(400, constraints.maxHeight * 0.46),
              child: _Preview(colors: colors, themeMode: settings.theme, page: previewPage),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: PillSegments<_Part>(
                colors: colors,
                options: const {_Part.frame: 'Page frame', _Part.header: 'Surah header', _Part.marker: 'Ayah marker'},
                selected: _part,
                onSelected: (part) => setState(() => _part = part),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 12, 4),
              child: SizedBox(
                height: 34,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(about,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, height: 1.3, color: colors.muted)),
                    ),
                    if (mixed)
                      TextButton(onPressed: applyAll, child: const Text('Match all', style: TextStyle(fontSize: 12))),
                  ],
                ),
              ),
            ),
            Expanded(
              child: GridView(
                key: ValueKey(_part),
                padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.paddingOf(context).bottom + 20),
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: switch (_part) {
                    _Part.frame => 460,
                    _Part.header => 460,
                    _Part.marker => 130,
                  },
                  mainAxisExtent: switch (_part) {
                    _Part.frame => 118,
                    _Part.header => 108,
                    _Part.marker => 150,
                  },
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                ),
                children: [
                  for (final item in editions)
                    _Tile(
                      colors: colors,
                      title: item.title,
                      selected: selected == item.id,
                      onTap: () => setters[_part]!(item.id),
                      child: _art(item.id, colors),
                    ),
                  for (final item in plain)
                    _Tile(
                      colors: colors,
                      title: item.title,
                      selected: selected == item.id,
                      onTap: () => setters[_part]!(item.id),
                      child: _art(item.id, colors),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The ornament itself.
  Widget _art(String id, AppColors colors) {
    const gold = Color(0xFFC59B27);
    if (id == 'minimal') {
      const edge = BorderSide(color: gold, width: 1.5);
      const inner = BorderSide(color: gold, width: 0.6);
      return const DecoratedBox(
        decoration: BoxDecoration(border: Border(top: edge, left: edge, right: edge)),
        child: Padding(
          padding: EdgeInsets.fromLTRB(3, 3, 3, 0),
          child: DecoratedBox(decoration: BoxDecoration(border: Border(top: inner, left: inner, right: inner))),
        ),
      );
    }
    if (id == 'none') return Icon(Icons.crop_free_rounded, size: 44, color: colors.muted);
    if (id == 'classic') {
      return Icon(
        _part == _Part.header ? Icons.text_fields_rounded : Icons.circle_outlined,
        size: 40,
        color: colors.muted,
      );
    }
    final folder = switch (_part) {
      _Part.frame => 'page-frames',
      _Part.header => 'surah-headers',
      _Part.marker => 'ayah-markers',
    };
    final art = AssetBytesLoader('assets/ornaments/$folder/$id.svg.vec');
    if (_part != _Part.frame) return SvgPicture(art, fit: BoxFit.contain);
    // A whole frame is too small to tell apart, so show the top of it, full width.
    return LayoutBuilder(
      builder: (context, box) => ClipRect(
        child: OverflowBox(
          alignment: Alignment.topCenter,
          minHeight: 0,
          maxHeight: double.infinity,
          child: SizedBox(
            width: box.maxWidth,
            height: box.maxWidth / 0.644,
            child: SvgPicture(art, fit: BoxFit.fill, alignment: Alignment.topCenter),
          ),
        ),
      ),
    );
  }
}

/// The chosen ornaments on a real mushaf page.
class _Preview extends StatelessWidget {
  final AppColors colors;
  final AppThemeMode themeMode;
  final int page;

  const _Preview({required this.colors, required this.themeMode, required this.page});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Padding(
            // Room for the page's shadow.
            padding: const EdgeInsets.only(top: 8),
            child: Center(
              child: AspectRatio(
                aspectRatio: 0.62,
                child: IgnorePointer(
                  child: BookPage(
                    pageNumber: page,
                    themeMode: themeMode,
                    // Laid out at phone size and scaled, so the header and footer keep their proportions.
                    child: FittedBox(
                      child: SizedBox(
                        width: 390,
                        height: 660,
                        child: MushafPageView(pageNumber: page, pageOnly: true, turnsOnSwipe: false),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        // Under the page, so it never covers it.
        Text('Live Ornament Preview',
            textScaler: TextScaler.noScaling,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: colors.muted)),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  final AppColors colors;
  final String title;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  const _Tile({
    required this.colors,
    required this.title,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.accent.withValues(alpha: 0.12) : colors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: selected ? colors.accent : colors.border, width: selected ? 2 : 1),
        ),
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
                  child: Column(
                    children: [
                      Expanded(child: Center(child: child)),
                      const SizedBox(height: 6),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.2,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          color: colors.foreground,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (selected)
                Positioned(top: 8, right: 8, child: Icon(Icons.check_circle_rounded, size: 20, color: colors.accent)),
            ],
          ),
        ),
      ),
    );
  }
}

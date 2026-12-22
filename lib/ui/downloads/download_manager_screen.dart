import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/qcf4_models.dart';
import '../../core/models/quran_types.dart';
import '../../core/services/offline_audio_service.dart';
import '../../core/theme/app_theme.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../../providers/download_provider.dart';
import '../../providers/settings_provider.dart';
import '../common/qalam.dart';

/// The small capsule buttons of this screen.
final _small = FilledButton.styleFrom(
  minimumSize: const Size(0, 38),
  padding: const EdgeInsets.symmetric(horizontal: 15),
  textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
);

class DownloadManagerScreen extends ConsumerStatefulWidget {
  const DownloadManagerScreen({super.key});

  @override
  ConsumerState<DownloadManagerScreen> createState() => _DownloadManagerScreenState();
}

class _DownloadManagerScreenState extends ConsumerState<DownloadManagerScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return "0 B";
    if (bytes < 1024) return "$bytes B";
    if (bytes < 1024 * 1024) return "${(bytes / 1024).toStringAsFixed(1)} KB";
    if (bytes < 1024 * 1024 * 1024) {
      return "${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB";
    }
    return "${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB";
  }

  @override
  Widget build(BuildContext context) {
    final downloadState = ref.watch(downloadProvider);
    final settings = ref.watch(settingsProvider);
    final colors = AppColors.fromMode(settings.theme);
    final language = settings.language;
    final downloadNotifier = ref.read(downloadProvider.notifier);

    // Filter surahs by search and status
    final filteredSurahs = <int>[];
    for (int s = 1; s <= 114; s++) {
      final info = SURAH_NAMES[s];
      final query = downloadState.searchQuery.trim().toLowerCase();
      if (query.isNotEmpty) {
        final matchesNum = s.toString() == query;
        final matchesEng = (info?.englishName.toLowerCase().contains(query) ?? false);
        final matchesAr = (info?.name.contains(query) ?? false);
        if (!matchesNum && !matchesEng && !matchesAr) continue;
      }

      final surahDownload = downloadState.surahInfoMap[s];
      final isComplete = surahDownload?.isComplete ?? false;

      if (downloadState.statusFilter == DownloadFilter.downloaded && !isComplete) {
        continue;
      }
      if (downloadState.statusFilter == DownloadFilter.notDownloaded && isComplete) {
        continue;
      }

      filteredSurahs.add(s);
    }

    final totalDownloadedCount = downloadState.downloadedSurahs.length;

    return WashScaffold(
      aura: Aura.sky,
      colors: colors,
      appBar: AppBar(
        title: const Text('Offline audio'),
        actions: [
          IconButton(
            tooltip: 'Refresh Status',
            onPressed: downloadNotifier.refreshStatus,
            icon: const Icon(Qalam.replay),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Storage Overview Card (Zero Horizontal Overflow) ──
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 4, AppSpace.gutter, 8),
            child: AuraCard(
              aura: Aura.sky,
              core: null,
              padding: const EdgeInsets.fromLTRB(18, 16, 6, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Total audio storage',
                          style: TextStyle(
                            fontSize: 14.5,
                            color: Aura.ink,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              _formatBytes(downloadState.totalStorageBytes),
                              style: AppText.display(Aura.ink, size: 32),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                              decoration: BoxDecoration(
                                color: const Color(0x66FFFFFF),
                                borderRadius: BorderRadius.circular(AppRadius.pill),
                              ),
                              child: Text(
                                '$totalDownloadedCount of 114 surahs',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Aura.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          downloadState.translated
                              ? '${language.englishName}: ${_formatBytes(downloadState.reciterStorageBytes)}'
                              : '${downloadState.selectedReciter.name}: ${_formatBytes(downloadState.reciterStorageBytes)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, color: Aura.ink),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(Qalam.more, color: Aura.ink),
                    color: colors.glass,
                    onSelected: (val) async {
                      if (val == 'clear_current') {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            backgroundColor: colors.glass,
                            title: const Text('Delete This Audio?'),
                            content: Text(
                              downloadState.translated
                                  ? 'Delete all downloaded ${language.englishName} audio files?'
                                  : 'Delete all audio for ${downloadState.selectedReciter.name}?',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Cancel'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                style: TextButton.styleFrom(foregroundColor: Colors.red),
                                child: const Text('Delete'),
                              ),
                            ],
                          ),
                        );
                        if (confirm == true) {
                          await downloadNotifier.deleteCurrentReciterStorage();
                        }
                      } else if (val == 'clear_all') {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            backgroundColor: colors.glass,
                            title: const Text('Clear All Offline Audio?'),
                            content: const Text(
                              'This deletes every downloaded recitation and translation. You will need a connection to listen again.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Cancel'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                style: TextButton.styleFrom(foregroundColor: Colors.red),
                                child: const Text('Delete All'),
                              ),
                            ],
                          ),
                        );
                        if (confirm == true) {
                          await downloadNotifier.clearAllCache();
                        }
                      }
                    },
                    itemBuilder: (ctx) => [
                      PopupMenuItem(
                        value: 'clear_current',
                        child: Text(
                          downloadState.translated
                              ? 'Clear ${language.englishName} Audio'
                              : 'Clear ${downloadState.selectedReciter.name} Audio',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'clear_all',
                        child: Text(
                          'Clear All Audio Storage',
                          style: TextStyle(fontSize: 13, color: Colors.red),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // ── Language Selector (Arabic reciter or translation) ──
          if (language.audio != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
              child: PillSegments<bool>(
                colors: colors,
                options: {false: 'Arabic recitation', true: '${language.englishName} audio'},
                selected: downloadState.translated,
                onSelected: downloadNotifier.showTranslation,
              ),
            ),

          // ── Reciter Dropdown (when Arabic selected - Overflow Protected) ──
          if (!downloadState.translated) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 8, AppSpace.gutter, 0),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: colors.glass,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<Reciter>(
                    value: downloadState.selectedReciter,
                    isExpanded: true,
                    dropdownColor: colors.surface,
                    style: TextStyle(
                      color: colors.foreground,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                    items: RECITERS.map((r) {
                      return DropdownMenuItem(
                        value: r,
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Text(
                                r.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              flex: 2,
                              child: Text(
                                r.arabicName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Amiri',
                                  fontSize: 13,
                                  color: colors.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (r) {
                      if (r != null) downloadNotifier.selectReciter(r);
                    },
                  ),
                ),
              ),
            ),
          ],

          // ── Batch Download Bar (Overflow Protected) ──
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 8, AppSpace.gutter, 0),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 9, 9, 9),
              decoration: BoxDecoration(
                color: colors.glass,
                borderRadius: BorderRadius.circular(28),
              ),
              child: downloadState.isBatchDownloading
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colors.foreground,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Downloading Surah ${downloadState.downloadingSurah ?? ''} (${downloadState.batchCompletedSurahs}/${downloadState.batchTotalSurahs})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: colors.foreground,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            TextButton(
                              onPressed: downloadNotifier.cancelDownload,
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.red,
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text('Cancel Batch', style: TextStyle(fontSize: 11)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: downloadState.totalProgress > 0
                                ? downloadState.currentProgress / downloadState.totalProgress
                                : null,
                            minHeight: 4,
                            backgroundColor: colors.border,
                            valueColor: AlwaysStoppedAnimation<Color>(colors.foreground),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Ayah ${downloadState.currentProgress} of ${downloadState.totalProgress}',
                          style: TextStyle(fontSize: 10, color: colors.muted),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'The whole Quran',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: colors.foreground,
                                ),
                              ),
                              Text(
                                totalDownloadedCount == 114
                                    ? 'All 114 surahs are offline'
                                    : '${114 - totalDownloadedCount} surahs to download',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13, color: colors.muted),
                              ),
                            ],
                          ),
                        ),
                        if (totalDownloadedCount < 114) ...[
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed:
                                downloadState.downloadingSurah != null ? null : downloadNotifier.downloadAllSurahs,
                            style: _small,
                            child: const Text('Download all'),
                          ),
                        ],
                      ],
                    ),
            ),
          ),

          // ── Search & Filter Chips ──
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 8, AppSpace.gutter, 0),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: TextField(
                      controller: _searchController,
                      onChanged: downloadNotifier.setSearchQuery,
                      style: TextStyle(fontSize: 15, color: colors.foreground),
                      decoration: InputDecoration(
                        hintText: 'Find a surah',
                        prefixIcon: Icon(Qalam.search, size: 18, color: colors.muted),
                        suffixIcon: downloadState.searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Qalam.close, size: 16),
                                onPressed: () {
                                  _searchController.clear();
                                  downloadNotifier.setSearchQuery('');
                                },
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButtonHideUnderline(
                  child: DropdownButton<DownloadFilter>(
                    value: downloadState.statusFilter,
                    dropdownColor: colors.surface,
                    style: TextStyle(fontSize: 14, color: colors.foreground),
                    items: const [
                      DropdownMenuItem(
                        value: DownloadFilter.all,
                        child: Text('All (114)'),
                      ),
                      DropdownMenuItem(
                        value: DownloadFilter.downloaded,
                        child: Text('Offline'),
                      ),
                      DropdownMenuItem(
                        value: DownloadFilter.notDownloaded,
                        child: Text('Pending'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) downloadNotifier.setStatusFilter(val);
                    },
                  ),
                ),
              ],
            ),
          ),

          // ── Error Banner if any ──
          if (downloadState.errorMessage != null) ...[
            Container(
              margin: const EdgeInsets.fromLTRB(AppSpace.gutter, 8, AppSpace.gutter, 0),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Qalam.warn, size: 16, color: Colors.red),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      downloadState.errorMessage!,
                      style: const TextStyle(fontSize: 11, color: Colors.red),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 4),

          // ── 114 Surahs List with Download Status & Size (Zero Overflow) ──
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 4, AppSpace.gutter, 20),
              itemCount: filteredSurahs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, idx) {
                final surahNum = filteredSurahs[idx];
                final info = SURAH_NAMES[surahNum];
                final ayahCount = SURAH_AYAH_COUNTS[surahNum - 1];

                final surahDownload = downloadState.surahInfoMap[surahNum];
                final isComplete = surahDownload?.isComplete ?? false;
                final isPartial = surahDownload?.isPartial ?? false;
                final downloadedBytes = surahDownload?.totalBytes ?? 0;
                final isDownloading = downloadState.downloadingSurah == surahNum;

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: colors.glass,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Row(
                    children: [
                      // Surah Number Badge
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isComplete ? Aura.sage.edge : colors.glass,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '$surahNum',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isComplete ? Aura.ink : colors.foreground,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),

                      // Surah Name info
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    info?.englishName ?? 'Surah $surahNum',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: colors.foreground,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    info?.name ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Amiri',
                                      fontSize: 13,
                                      color: colors.muted,
                                    ),
                                  ),
                                ),
                                if (!isPartial) ...[
                                  const SizedBox(width: 7),
                                  Flexible(
                                    child: Text(
                                      isComplete && downloadedBytes > 0
                                          ? _formatBytes(downloadedBytes)
                                          : '$ayahCount ayahs',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 12, color: colors.muted),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Action Button (Downloading / Completed / Partial / Download)
                      if (isDownloading) ...[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                value: downloadState.totalProgress > 0
                                    ? downloadState.currentProgress / downloadState.totalProgress
                                    : null,
                                strokeWidth: 2.0,
                                color: colors.foreground,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${downloadState.currentProgress}/$ayahCount',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: colors.foreground,
                              ),
                            ),
                            IconButton(
                              onPressed: downloadNotifier.cancelDownload,
                              icon: const Icon(Qalam.close, size: 16),
                              color: Colors.red,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              tooltip: 'Cancel download',
                            ),
                          ],
                        ),
                      ] else if (isComplete) ...[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                              decoration: BoxDecoration(
                                color: Aura.sage.edge,
                                borderRadius: BorderRadius.circular(AppRadius.pill),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Qalam.checkCircle, size: 15, color: Aura.ink),
                                  const SizedBox(width: 3),
                                  Text(
                                    'Offline',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Aura.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => downloadNotifier.deleteSurah(surahNum),
                              icon: const Icon(Qalam.trash, size: 20),
                              color: colors.muted,
                              padding: const EdgeInsets.only(left: 6),
                              constraints: const BoxConstraints(),
                              tooltip: 'Delete offline audio',
                            ),
                          ],
                        ),
                      ] else if (isPartial) ...[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FilledButton(
                              onPressed: () => downloadNotifier.downloadSurah(surahNum),
                              style: _small.copyWith(
                                // Pale, not lit like the main button.
                                backgroundBuilder: (_, __, child) => child ?? const SizedBox(),
                                backgroundColor: WidgetStatePropertyAll(Aura.clay.edge),
                                foregroundColor: const WidgetStatePropertyAll(Aura.ink),
                              ),
                              child: Text('Resume ${surahDownload?.downloadedCount}/$ayahCount'),
                            ),
                            IconButton(
                              onPressed: () => downloadNotifier.deleteSurah(surahNum),
                              icon: const Icon(Qalam.trash, size: 20),
                              color: colors.muted,
                              padding: const EdgeInsets.only(left: 8),
                              constraints: const BoxConstraints(),
                              tooltip: 'Delete partial audio',
                            ),
                          ],
                        ),
                      ] else ...[
                        FilledButton(
                          onPressed: () => downloadNotifier.downloadSurah(surahNum),
                          style: _small.copyWith(
                            // Pale, not lit like the main button.
                            backgroundBuilder: (_, __, child) => child ?? const SizedBox(),
                            backgroundColor: WidgetStatePropertyAll(colors.glass),
                            foregroundColor: WidgetStatePropertyAll(colors.foreground),
                          ),
                          child: const Text('Download'),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

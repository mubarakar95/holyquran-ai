import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/settings_provider.dart';
import 'book_page.dart';
import 'mushaf_page_view.dart';

class PageFlipBookWidget extends ConsumerWidget {
  final int currentPage;
  final bool turnsOnSwipe;

  const PageFlipBookWidget({
    super.key,
    required this.currentPage,
    this.turnsOnSwipe = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(settingsProvider.select((s) => s.theme));
    // In RTL Mushaf:
    // Right page is odd (currentPage)
    // Left page is even (currentPage + 1)
    final rightPage = currentPage % 2 == 1 ? currentPage : currentPage - 1;
    final leftPage = rightPage + 1 <= 604 ? rightPage + 1 : null;

    Widget page(int number) => Expanded(
          child: BookPage(
            pageNumber: number,
            themeMode: theme,
            child: MushafPageView(pageNumber: number, isSinglePage: false, turnsOnSwipe: turnsOnSwipe),
          ),
        );

    return Row(
      children: [
        // Left Page (Even)
        if (leftPage != null) page(leftPage) else const Spacer(),
        // Right Page (Odd)
        page(rightPage),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../providers/recite_provider.dart';

/// Keeps the checker's page alive, out of sight, once it has been opened.
class ReciteHost extends ConsumerWidget {
  const ReciteHost({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(reciteProvider.notifier).view;
    return ValueListenableBuilder(
      valueListenable: view,
      builder: (context, controller, _) => controller == null
          ? const SizedBox.shrink()
          : ExcludeSemantics(
              child: IgnorePointer(
                child: SizedBox(width: 1, height: 1, child: WebViewWidget(controller: controller)),
              ),
            ),
    );
  }
}

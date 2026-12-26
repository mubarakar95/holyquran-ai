import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web/web.dart' as web;

import '../../core/theme/app_theme.dart';
import '../../providers/app_tab_provider.dart';
import '../../providers/quran_page_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/welcome_provider.dart';
import '../common/motion.dart';
import '../explore/surah_screen.dart';
import '../journey/journey_screen.dart';
import '../mushtabihat/mushtabihat_screen.dart';
import '../practice/plan_screen.dart';

extension type _Order._(JSObject _) implements JSObject {
  external String? get screen;
  external String? get theme;
}

bool get _framed => web.window.parent != null && web.window.parent != web.window;

/// The phone drawn around the frame has a clock at the top and a bar to swipe
/// at the bottom, which the browser knows nothing of.
const _clear = EdgeInsets.only(top: 50, bottom: 14);

/// What the device covers of the window.
EdgeInsets deviceInsets(BuildContext context) =>
    _framed ? _clear : MediaQueryData.fromView(View.of(context)).viewPadding;

/// Takes orders from the page around the app, and only from the same site.
class DemoFrame extends ConsumerStatefulWidget {
  final GlobalKey<NavigatorState> navigator;
  final Widget child;
  const DemoFrame({super.key, required this.navigator, required this.child});

  @override
  ConsumerState<DemoFrame> createState() => _DemoFrameState();
}

class _DemoFrameState extends ConsumerState<DemoFrame> {
  late final JSFunction _listener = _hear.toJS;

  @override
  void initState() {
    super.initState();
    // Opened by itself, on a phone, at a screen of its own.
    if (Uri.base.queryParameters['screen'] case final screen?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (Uri.base.queryParameters['theme'] case final theme?) {
          ref.read(settingsProvider.notifier).setTheme(AppThemeMode.fromString(theme));
        }
        _open(screen);
      });
    }
    if (!_framed) return;
    web.window.addEventListener('message', _listener);
    WidgetsBinding.instance.addPostFrameCallback((_) => _tell('ready'));
  }

  @override
  void dispose() {
    web.window.removeEventListener('message', _listener);
    super.dispose();
  }

  void _tell(String what) =>
      web.window.parent?.postMessage({'app': what}.jsify(), web.window.location.origin.toJS);

  void _hear(web.MessageEvent event) {
    if (event.origin != web.window.location.origin || !event.data.isA<JSObject>()) return;
    final order = event.data as _Order;
    if (order.theme case final theme?) {
      ref.read(settingsProvider.notifier).setTheme(AppThemeMode.fromString(theme));
    }
    if (order.screen case final screen?) _open(screen);
  }

  void _open(String screen) {
    ref.read(welcomedProvider.notifier).finish();
    ref.read(quranPageProvider.notifier).openAyahSheet(null);
    // The app's first screen may only now be put in place.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navigator = widget.navigator.currentState;
      if (navigator == null) return;
      navigator.popUntil((route) => route.isFirst);
      final tab = switch (screen) {
        'read' || 'words' => AppTab.explore,
        'mushaf' => AppTab.mushaf,
        'you' => AppTab.you,
        _ => AppTab.practice,
      };
      if (tab == AppTab.mushaf) ref.read(quranPageProvider.notifier).goToPage(604);
      ref.read(appTabProvider.notifier).state = tab;
      final over = switch (screen) {
        'words' => const SurahScreen(surah: 54, ayah: 17),
        'path' => const JourneyScreen(),
        'plan' => const PlanScreen(),
        'pairs' => const MushtabihatScreen(),
        _ => null,
      };
      if (over != null) navigator.push(OpenRoute<void>(builder: (_) => over));
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  Widget build(BuildContext context) {
    if (!_framed) return widget.child;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(padding: _clear, viewPadding: _clear),
      child: widget.child,
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/app_tab_provider.dart';
import '../common/app_ui.dart';

const _tabs = {
  AppTab.practice: (Icons.psychology_outlined, Icons.psychology_rounded, 'Hifz'),
  AppTab.explore: (Icons.local_library_outlined, Icons.local_library_rounded, 'Read'),
  AppTab.mushaf: (Icons.menu_book_outlined, Icons.menu_book_rounded, 'Mushaf'),
  AppTab.ask: (Icons.auto_awesome_outlined, Icons.auto_awesome_rounded, 'Ask'),
  AppTab.you: (Icons.account_circle_outlined, Icons.account_circle_rounded, 'You'),
};

/// The glass tab bar. A bright lens slides under the chosen tab.
class FloatingTabBar extends StatelessWidget {
  final AppColors colors;
  final List<AppTab> tabs;
  final AppTab selected;
  final ValueChanged<AppTab> onSelected;

  const FloatingTabBar({
    super.key,
    required this.colors,
    required this.tabs,
    required this.selected,
    required this.onSelected,
  });

  static const double _height = 54;

  @override
  Widget build(BuildContext context) {
    final index = tabs.indexOf(selected).clamp(0, tabs.length - 1);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 4, AppSpace.gutter, 0),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: GlassPanel(
              colors: colors,
              padding: const EdgeInsets.all(5),
              child: SizedBox(
                height: _height,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth / tabs.length;
                    return Stack(
                      children: [
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 380),
                          curve: Curves.easeOutBack,
                          left: width * index,
                          width: width,
                          top: 0,
                          bottom: 0,
                          child: _lens(),
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [for (final tab in tabs) Expanded(child: _item(tab))],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _lens() {
    final dark = colors.isDark;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0x2EFFFFFF), Color(0x14FFFFFF)]
              : const [Color(0xF2FFFFFF), Color(0xB3FFFFFF)],
        ),
        border: Border.all(color: dark ? const Color(0x2EFFFFFF) : const Color(0xE6FFFFFF)),
        boxShadow: dark
            ? null
            : const [BoxShadow(color: Color(0x1A000000), blurRadius: 10, offset: Offset(0, 3))],
      ),
    );
  }

  Widget _item(AppTab tab) {
    final (idle, filled, label) = _tabs[tab]!;
    final active = tab == selected;
    final color = active ? colors.accent : colors.foreground.withValues(alpha: 0.72);
    return Semantics(
      button: true,
      selected: active,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onSelected(tab);
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: active ? 1.08 : 1,
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutBack,
              child: Icon(active ? filled : idle, size: 23, color: color),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

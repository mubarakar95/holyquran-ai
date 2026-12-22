import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/app_tab_provider.dart';
import '../common/app_ui.dart';
import '../common/aura.dart';
import '../common/light.dart';
import '../common/qalam.dart';

const _tabs = {
  AppTab.practice: (Qalam.hifz, 'Hifz'),
  AppTab.explore: (Qalam.read, 'Read'),
  AppTab.mushaf: (Qalam.mushaf, 'Mushaf'),
  AppTab.ask: (Qalam.ask, 'Ask'),
  AppTab.you: (Qalam.you, 'You'),
};

/// Each place has its own light, on its page as in the tab bar.
extension TabLight on AppTab {
  Aura get aura => switch (this) {
        AppTab.practice => Aura.orchid,
        AppTab.explore => Aura.sage,
        AppTab.mushaf => Aura.clay,
        AppTab.ask => Aura.sky,
        AppTab.you => Aura.spark,
      };
}

/// A bar of glass with a drop of light in it. The drop runs to the tab that is
/// chosen, stretching on the way, or follows a finger along the bar.
class FloatingTabBar extends StatefulWidget {
  final AppColors colors;
  final List<AppTab> tabs;
  final AppTab selected;
  final ValueChanged<AppTab> onSelected;

  /// Draws in while the page is being scrolled down.
  final bool compact;

  /// Holds its light still. Over the mushaf each frame would draw the whole
  /// page again.
  final bool still;

  const FloatingTabBar({
    super.key,
    required this.colors,
    required this.tabs,
    required this.selected,
    required this.onSelected,
    this.compact = false,
    this.still = false,
  });

  @override
  State<FloatingTabBar> createState() => _FloatingTabBarState();
}

class _FloatingTabBarState extends State<FloatingTabBar> with TickerProviderStateMixin {
  static const double _height = 66;
  static const double _inset = 6;

  /// How many plain slots the chosen tab is wide.
  static const double _wide = 1.75;

  late final double _start = widget.tabs.indexOf(widget.selected).toDouble();

  /// The drop's two ends: one runs ahead, the other is drawn after it.
  late final _head = AnimationController.unbounded(vsync: this, value: _start);
  late final _tail = AnimationController.unbounded(vsync: this, value: _start);
  final _shader = Light.aura?.fragmentShader();
  double? _finger;
  int? _under;

  static final _quick = SpringDescription.withDampingRatio(mass: 1, stiffness: 420, ratio: 0.8);
  static final _slow = SpringDescription.withDampingRatio(mass: 1, stiffness: 170, ratio: 0.86);

  void _run(double to) {
    if (!Ambient.moves(context)) {
      _head.value = to;
      _tail.value = to;
      return;
    }
    _head.animateWith(SpringSimulation(_quick, _head.value, to, _head.velocity));
    _tail.animateWith(SpringSimulation(_slow, _tail.value, to, _tail.velocity));
  }

  @override
  void didUpdateWidget(FloatingTabBar old) {
    super.didUpdateWidget(old);
    final to = widget.tabs.indexOf(widget.selected).toDouble();
    if ((old.selected != widget.selected || old.tabs.length != widget.tabs.length) && _finger == null) _run(to);
  }

  @override
  void dispose() {
    _head.dispose();
    _tail.dispose();
    _shader?.dispose();
    super.dispose();
  }

  void _choose(int i) {
    if (widget.tabs[i] != widget.selected) HapticFeedback.selectionClick();
    widget.onSelected(widget.tabs[i]);
  }

  void _follow(double x, double width) {
    final last = widget.tabs.length - 1;
    final at = ((x - _inset) / (width - 2 * _inset) * (last + 1) - 0.5).clamp(0.0, last.toDouble());
    _finger = at;
    if (at.round() != _under) {
      if (_under != null) HapticFeedback.selectionClick();
      _under = at.round();
    }
    _head.value = at;
    _tail.animateWith(SpringSimulation(_quick, _tail.value, at, _tail.velocity));
  }

  void _letGo() {
    final at = _finger?.round();
    _finger = null;
    _under = null;
    if (at == null) return;
    _run(at.toDouble());
    _choose(at);
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.colors.isDark;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        height: _height + 6,
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutBack,
          padding: widget.compact
              ? const EdgeInsets.fromLTRB(46, 14, 46, 0)
              : const EdgeInsets.fromLTRB(AppSpace.gutter, 6, AppSpace.gutter, 0),
          // No wider than a hand's reach on a tablet.
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 560),
              height: double.infinity,
              child: GlassPanel(
                colors: widget.colors,
                padding: EdgeInsets.zero,
                child: LayoutBuilder(
                  builder: (context, box) => GestureDetector(
                    onHorizontalDragStart: (d) => _follow(d.localPosition.dx, box.maxWidth),
                    onHorizontalDragUpdate: (d) => _follow(d.localPosition.dx, box.maxWidth),
                    onHorizontalDragEnd: (_) => _letGo(),
                    onHorizontalDragCancel: _letGo,
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_head, _tail]),
                      builder: (context, _) => _bar(context, box.biggest, dark),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bar(BuildContext context, Size size, bool dark) {
    final count = widget.tabs.length;
    final at = (_head.value + _tail.value) / 2;
    // The slots give way to the chosen one as the drop passes over them.
    double share(int i) => 1 + (_wide - 1) * max(0, 1 - (i - at).abs());
    final whole = [for (var i = 0; i < count; i++) share(i)].fold(0.0, (a, b) => a + b);
    final unit = (size.width - 2 * _inset) / whole;
    final edges = [_inset];
    for (var i = 0; i < count; i++) {
      edges.add(edges.last + share(i) * unit);
    }

    // Where one end of the drop lies, between the slots it is between.
    (double, double) span(double p) {
      final q = p.clamp(0.0, count - 1.0);
      final i = min(q.floor(), count - 2), f = q - i;
      double mix(double a, double b) => a + (b - a) * f;
      return (mix(edges[i], edges[i + 1]), mix(edges[i + 1], edges[i + 2]));
    }

    final (headLeft, headRight) = span(_head.value);
    final (tailLeft, tailRight) = span(_tail.value);
    final left = min(headLeft, tailLeft), right = max(headRight, tailRight);
    // What it gains in length it loses in height.
    final thin = min(9.0, (_head.value - _tail.value).abs() * 11);
    final drop = Rect.fromLTRB(left, _inset + thin / 2, right, size.height - _inset - thin / 2);
    final low = at.clamp(0.0, count - 1.0).floor(), high = min(low + 1, count - 1);
    final aura = Aura.lerp(widget.tabs[low].aura, widget.tabs[high].aura, (at - low).clamp(0.0, 1.0));

    return Stack(
      children: [
        // Its light, on the glass around it.
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(drop.center.dx / size.width * 2 - 1, 0.3),
                  radius: 1.9,
                  colors: [aura.mid.withValues(alpha: dark ? 0.42 : 0.30), aura.edge.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
        ),
        Positioned.fromRect(
          rect: drop,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: AuraPainter(
                aura: aura,
                core: const AuraInset(11),
                radius: AppRadius.pill,
                shader: _shader,
                cast: 0.8,
                repaint: widget.still ? null : Ambient.of(context),
              ),
            ),
          ),
        ),
        for (var i = 0; i < count; i++)
          Positioned(
            left: edges[i],
            width: edges[i + 1] - edges[i],
            top: 0,
            bottom: 0,
            child: _item(i, max(0, 1 - (i - at).abs())),
          ),
      ],
    );
  }

  /// A tab, [lit] from 0 to 1 as the drop comes over it.
  Widget _item(int i, double lit) {
    final (icon, label) = _tabs[widget.tabs[i]]!;
    final idle = widget.colors.foreground.withValues(alpha: 0.78);
    final ink = Color.lerp(idle, Colors.white, Curves.easeIn.transform(lit))!;
    // The nuqta falls into its place as the light arrives.
    final set = lit == 0 ? 1.0 : Curves.easeOutBack.transform(((lit - 0.35) / 0.65).clamp(0, 1));
    return Semantics(
      button: true,
      selected: widget.tabs[i] == widget.selected,
      label: label,
      excludeSemantics: true,
      onTap: () => _choose(i),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _choose(i),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                QalamIcon(
                  icon,
                  size: 25,
                  color: ink,
                  nuqta: Color.lerp(idle, Aura.needle, lit),
                  set: lit < 0.02 ? 1 : set,
                ),
                if (lit > 0.5)
                  ClipRect(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: ((lit - 0.5) * 2).clamp(0, 1),
                      child: Padding(
                        padding: const EdgeInsets.only(left: 7, right: 3),
                        child: Opacity(
                          opacity: ((lit - 0.6) / 0.4).clamp(0, 1),
                          child: Text(
                            label,
                            maxLines: 1,
                            textScaler: TextScaler.noScaling,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

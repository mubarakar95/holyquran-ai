import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import 'aura.dart';
import 'light.dart';
import 'motion.dart';
import 'qalam.dart';

/// 1703 as "1,703".
String grouped(int n) => n < 1000 ? '$n' : '${n ~/ 1000},${'${n % 1000}'.padLeft(3, '0')}';

/// A floating pane of glass: what is behind shows through, blurred and a
/// little richer in colour, with light caught along the rim. The shape of the
/// tab bar, reader header and toolbar.
class GlassPanel extends StatelessWidget {
  final AppColors colors;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  const GlassPanel({
    super.key,
    required this.colors,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    this.radius = AppRadius.pill,
  });

  /// Boosts saturation so the colours behind the blur don't turn grey.
  static const List<double> _vivid = [
    1.574, -0.5148, -0.0592, 0, 0, //
    -0.1524, 1.2111, -0.0587, 0, 0, //
    -0.1524, -0.5148, 1.6672, 0, 0, //
    0, 0, 0, 1, 0,
  ];

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius);
    final dark = colors.isDark;
    final tint = dark ? const Color(0xFF26262C) : colors.surface;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.45 : 0.12),
            blurRadius: 28,
            spreadRadius: -4,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: BackdropFilter(
          filter: ImageFilter.compose(
            outer: const ColorFilter.matrix(_vivid),
            inner: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
          ),
          child: CustomPaint(
            foregroundPainter: GlassRim(radius: radius, dark: dark),
            child: Material(
              type: MaterialType.transparency,
              child: Ink(
                decoration: BoxDecoration(
                  borderRadius: corners,
                  // Lighter at the top, where the light falls.
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.alphaBlend(Colors.white.withValues(alpha: dark ? 0.07 : 0.35), tint)
                          .withValues(alpha: dark ? 0.70 : 0.66),
                      tint.withValues(alpha: dark ? 0.62 : 0.54),
                    ],
                  ),
                ),
                child: Padding(padding: padding, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A large pane of clear glass over the page.
class AppCard extends StatelessWidget {
  final AppColors colors;
  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Fill, when it is not plain glass.
  final Color? color;
  final VoidCallback? onTap;

  const AppCard({
    super.key,
    required this.colors,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.pad),
    this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(AppRadius.card);
    final dark = colors.isDark;
    final glass = colors.surface;
    return CustomPaint(
      painter: _CardShadow(dark: dark),
      foregroundPainter: GlassRim(radius: AppRadius.card, dark: dark),
      child: Material(
        type: MaterialType.transparency,
        clipBehavior: Clip.antiAlias,
        shape: RoundedSuperellipseBorder(borderRadius: corners),
        child: Ink(
          decoration: BoxDecoration(
            color: color,
            gradient: color != null
                ? null
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: dark
                        ? const [Color(0x2EFFFFFF), Color(0x12FFFFFF)]
                        : [glass.withValues(alpha: 0.78), glass.withValues(alpha: 0.46)],
                  ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// A soft shadow around glass, and none under it, where it would show through.
class _CardShadow extends CustomPainter {
  final bool dark;
  const _CardShadow({required this.dark});

  @override
  void paint(Canvas canvas, Size size) => castAround(
        canvas,
        RSuperellipse.fromRectAndRadius(Offset.zero & size, const Radius.circular(AppRadius.card)),
        dark ? const Color(0x66000000) : const Color(0x2E403A66),
      );

  @override
  bool shouldRepaint(_CardShadow old) => old.dark != dark;
}

/// A small pane to choose, such as an answer. Clear at first, it fills with the
/// light of [lit] and gives under a finger.
class GlassChoice extends StatelessWidget {
  final AppColors colors;
  final Aura? lit;
  final double radius;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Widget child;

  const GlassChoice({
    super.key,
    required this.colors,
    this.lit,
    this.radius = 28,
    required this.padding,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final lit = this.lit;
    final glass = colors.glass;
    return Springy(
      radius: radius,
      enabled: onTap != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: CustomPaint(
          foregroundPainter: GlassRim(radius: radius, dark: colors.isDark && lit == null),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOut,
            padding: padding,
            decoration: ShapeDecoration(
              shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(radius)),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: lit == null
                    ? [glass.withValues(alpha: min(1, glass.a * 1.25)), glass, glass.withValues(alpha: glass.a * 0.85)]
                    : [lit.shift, lit.edge, Color.lerp(lit.edge, lit.mid, 0.6)!],
              ),
              shadows: lit == null
                  ? const []
                  : [BoxShadow(color: lit.mid.withValues(alpha: 0.4), blurRadius: 16, offset: const Offset(0, 6))],
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Rows inside one card, separated by faint lines.
class AppGroup extends StatelessWidget {
  final AppColors colors;
  final List<Widget> children;

  const AppGroup({super.key, required this.colors, required this.children});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      colors: colors,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(indent: 60, endIndent: AppSpace.pad),
            children[i],
          ],
        ],
      ),
    );
  }
}

class AppRow extends StatelessWidget {
  final AppColors colors;
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Colour of the icon tile.
  final Color? tint;

  const AppRow({
    super.key,
    required this.colors,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onTapDown: (_) => PressedAt.note(context, radius: AppRadius.tile),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.pad, vertical: 9),
        child: Row(
          children: [
            IconTile(icon, tint: tint ?? colors.accent),
            const SizedBox(width: AppSpace.pad),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: colors.foreground),
                  ),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Text(subtitle!, style: TextStyle(fontSize: 12.5, color: colors.muted)),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing ?? Icon(Qalam.chevronRight, size: 18, color: colors.muted),
          ],
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final AppColors colors;
  final String title;
  final String? action;
  final VoidCallback? onAction;

  const SectionTitle({
    super.key,
    required this.colors,
    required this.title,
    this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, AppSpace.section, 0, AppSpace.gap),
      child: Row(
        children: [
          Expanded(child: Text(title, style: AppText.title(colors.foreground, size: 17))),
          if (action != null)
            InkWell(
              onTap: onAction,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(action!,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: colors.foreground)),
              ),
            ),
        ],
      ),
    );
  }
}

/// A screen of its own on the misty page.
class WashScaffold extends StatelessWidget {
  final AppColors colors;

  /// Whose colours the page takes.
  final Aura aura;
  final PreferredSizeWidget? appBar;
  final Widget body;

  const WashScaffold({super.key, required this.colors, this.aura = Aura.orchid, this.appBar, required this.body});

  @override
  Widget build(BuildContext context) => PageWash(
        colors: colors,
        aura: aura,
        shade: appBar == null,
        child: Scaffold(backgroundColor: Colors.transparent, appBar: appBar, body: body),
      );
}

/// A scrolling screen with the soft colour wash and large title at the top.
class WashScreen extends StatelessWidget {
  final AppColors colors;
  final String title;
  final String? subtitle;

  /// Beside the title, such as a streak.
  final Widget? trailing;
  final Aura aura;
  final List<Widget> children;

  const WashScreen({
    super.key,
    required this.colors,
    this.aura = Aura.orchid,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return PageWash(
      colors: colors,
      aura: aura,
      shade: true,
      child: ListView(
        // Bottom padding clears the floating tab bar.
        padding: EdgeInsets.fromLTRB(AppSpace.gutter, padding.top + 14, AppSpace.gutter, padding.bottom + 20),
        children: Reveal.all([
          ScreenTitle(colors: colors, title: title, subtitle: subtitle, trailing: trailing),
          const SizedBox(height: 14),
          ...children,
        ]),
      ),
    );
  }
}

/// Segmented pill, e.g. Surah / Juz or Light / Creme / Dark.
class PillSegments<T> extends StatelessWidget {
  final AppColors colors;
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelected;

  const PillSegments({
    super.key,
    required this.colors,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final dark = colors.isDark;
    final at = options.keys.toList().indexOf(selected);
    final last = options.length - 1;
    return CustomPaint(
      foregroundPainter: GlassRim(radius: AppRadius.pill, dark: dark, strength: 0.7),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: dark ? const Color(0x1FFFFFFF) : colors.foreground.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Stack(
          children: [
            // The bead of glass slides to what is chosen.
            Positioned.fill(
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 460),
                curve: Curves.easeOutBack,
                alignment: Alignment(last == 0 ? 0 : (at / last) * 2 - 1, 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / options.length,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: dark ? const Color(0xFF55525F) : Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      boxShadow: const [BoxShadow(color: Color(0x24000000), blurRadius: 10, offset: Offset(0, 3))],
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (final entry in options.entries)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onSelected(entry.key);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Center(
                          child: Text(
                            entry.value,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: entry.key == selected ? FontWeight.w700 : FontWeight.w500,
                              color: colors.foreground.withValues(alpha: entry.key == selected ? 1 : 0.75),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A screen's name, a line under it, and something small beside it.
class ScreenTitle extends StatelessWidget {
  final AppColors colors;
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const ScreenTitle({super.key, required this.colors, required this.title, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.display(colors.foreground, size: 34)),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(subtitle!, style: TextStyle(fontSize: 14, color: colors.muted)),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: AppSpace.gap), trailing!],
        ],
      ),
    );
  }
}

/// An icon in a pastel circle of its colour.
class IconTile extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final double size;

  const IconTile(this.icon, {super.key, required this.tint, this.size = 38});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: const Alignment(-0.4, -0.6),
            radius: 1.1,
            colors: [Colors.white, Color.lerp(Colors.white, tint, 0.3)!, Color.lerp(Colors.white, tint, 0.62)!],
          ),
        ),
        child: QalamIcon(icon, size: size * 0.54, color: Aura.ink, nuqta: Color.lerp(tint, Aura.ink, 0.1)),
      );
}

/// A short fact in a capsule, such as the length of a streak.
class StatPill extends StatelessWidget {
  final AppColors colors;
  final IconData icon;
  final Color tint;
  final String text;
  final String? semantics;

  const StatPill({
    super.key,
    required this.colors,
    required this.icon,
    required this.tint,
    required this.text,
    this.semantics,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semantics,
      excludeSemantics: semantics != null,
      child: Container(
        padding: const EdgeInsets.fromLTRB(9, 7, 12, 7),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: tint),
            const SizedBox(width: 5),
            Text(text, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: colors.foreground)),
          ],
        ),
      ),
    );
  }
}

/// A square of the bento grid: an icon glowing in its corner, then what it is
/// and one line on it.
class BentoTile extends StatelessWidget {
  final Aura aura;
  final IconData icon;
  final String title;
  final String subtitle;

  /// Glows behind its icon. Without it the tile is plain pastel.
  final bool lit;
  final Widget? corner;
  final VoidCallback? onTap;

  const BentoTile({
    super.key,
    required this.aura,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.lit = true,
    this.corner,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AuraCard(
      aura: aura,
      core: lit ? const AuraSpot(x: 33, y: 33, size: Size.square(34)) : null,
      padding: const EdgeInsets.all(AppSpace.pad),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(children: [AuraKnob(icon, size: 40, aura: aura), const Spacer(), if (corner != null) corner!]),
          const SizedBox(height: 24),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: Aura.ink),
              ),
              const SizedBox(height: 1),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, height: 1.25, color: Aura.ink),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Tiles side by side, all as tall as the tallest.
class BentoRow extends StatelessWidget {
  final List<Widget> children;
  final List<int>? flex;

  const BentoRow({super.key, required this.children, this.flex});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.gap),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpace.gap),
              Expanded(flex: flex?[i] ?? 1, child: children[i]),
            ],
          ],
        ),
      ),
    );
  }
}

/// A surah or juz number in a small circle.
class NumberBadge extends StatelessWidget {
  final AppColors colors;
  final int number;
  final bool active;

  const NumberBadge({super.key, required this.colors, required this.number, this.active = false});

  @override
  Widget build(BuildContext context) => Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: active ? colors.accent : colors.border.withValues(alpha: 0.55),
        ),
        child: Text(
          '$number',
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: active ? colors.onAccent : colors.muted,
          ),
        ),
      );
}

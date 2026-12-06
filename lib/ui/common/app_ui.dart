import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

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
            foregroundPainter: _RimPainter(radius: radius, dark: dark),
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

/// The hairline rim of a [GlassPanel]: bright above, faint along the sides.
class _RimPainter extends CustomPainter {
  final double radius;
  final bool dark;

  const _RimPainter({required this.radius, required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.5);
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius.clamp(0, size.shortestSide / 2)));
    canvas.drawRRect(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0x55FFFFFF), Color(0x0DFFFFFF), Color(0x26FFFFFF)]
              : const [Color(0xFFFFFFFF), Color(0x08000000), Color(0xB3FFFFFF)],
          stops: const [0, 0.5, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _RimPainter old) => old.radius != radius || old.dark != dark;
}

/// A large rounded card. Borderless in light themes, hairline in dark.
class AppCard extends StatelessWidget {
  final AppColors colors;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const AppCard({
    super.key,
    required this.colors,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(AppRadius.card);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: colors.isDark
            ? null
            : [
                BoxShadow(
                  color: colors.foreground.withValues(alpha: 0.06),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: Material(
        color: colors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: corners,
          side: colors.isDark ? BorderSide(color: colors.border) : BorderSide.none,
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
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
            if (i > 0) const Divider(indent: 20, endIndent: 20),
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

  const AppRow({
    super.key,
    required this.colors,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            Icon(icon, size: 22, color: colors.accent),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: colors.foreground),
                  ),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(subtitle!, style: TextStyle(fontSize: 13, color: colors.muted)),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing ?? Icon(Icons.chevron_right_rounded, color: colors.muted),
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
      padding: const EdgeInsets.fromLTRB(4, 28, 4, 12),
      child: Row(
        children: [
          Expanded(child: Text(title, style: AppText.title(colors.foreground))),
          if (action != null)
            InkWell(
              onTap: onAction,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text('$action ›', style: TextStyle(fontSize: 14, color: colors.muted)),
              ),
            ),
        ],
      ),
    );
  }
}

/// A scrolling screen with the soft colour wash and serif title at the top.
class WashScreen extends StatelessWidget {
  final AppColors colors;
  final String title;
  final String? subtitle;
  final List<Widget> children;

  const WashScreen({
    super.key,
    required this.colors,
    required this.title,
    this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.wash, colors.background],
          stops: const [0.0, 0.45],
        ),
      ),
      child: ListView(
        // Bottom padding clears the floating tab bar.
        padding: EdgeInsets.fromLTRB(20, padding.top + 24, 20, padding.bottom + 24),
        children: [
          Text(title, style: AppText.display(colors.foreground, size: 38)),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(subtitle!, style: TextStyle(fontSize: 16, color: colors.muted)),
            ),
          const SizedBox(height: 24),
          ...children,
        ],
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
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.border.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        children: [
          for (final entry in options.entries)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelected(entry.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: entry.key != selected
                        ? Colors.transparent
                        // The card colour is too close to the track in dark.
                        : colors.isDark ? const Color(0xFF45454D) : colors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    entry.value,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: entry.key == selected ? FontWeight.w700 : FontWeight.w500,
                      color: entry.key == selected ? colors.foreground : colors.muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

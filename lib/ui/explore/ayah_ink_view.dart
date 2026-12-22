import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/models/ayah_ink.dart';
import '../common/aura.dart';
import '../common/light.dart';

/// Colours an ayah is written in.
class InkColours {
  final Color text;

  /// Words still to be recited, while one is.
  final Color waiting;
  final Color ring;
  final Color label;

  const InkColours({required this.text, required this.waiting, required this.ring, required this.label});

  static InkColours lerp(InkColours a, InkColours b, double t) => InkColours(
        text: Color.lerp(a.text, b.text, t)!,
        waiting: Color.lerp(a.waiting, b.waiting, t)!,
        ring: Color.lerp(a.ring, b.ring, t)!,
        label: Color.lerp(a.label, b.label, t)!,
      );
}

/// An ayah in the mushaf's hand, set in lines as wide as there is room for,
/// from right to left. With [labels] each word stands over its meaning.
///
/// Its words are drawn once into a picture and coloured from there, so light
/// can move behind them at little cost.
class AyahInkView extends StatefulWidget {
  final AyahInk ink;
  final double size;
  final InkColours colours;

  /// A meaning for each word. An empty one belongs to the word before.
  final List<String>? labels;
  final TextStyle labelStyle;
  final TextDirection labelDirection;

  /// Words being recited now.
  final List<int> spoken;

  /// The word that was tapped.
  final int? picked;
  final ValueChanged<int>? onWord;
  final VoidCallback? onRing;

  /// Told of the line being recited, whenever it moves on to another.
  final void Function(RenderBox box, Rect line)? onLine;

  const AyahInkView({
    super.key,
    required this.ink,
    required this.size,
    required this.colours,
    this.labels,
    this.labelStyle = const TextStyle(),
    this.labelDirection = TextDirection.ltr,
    this.spoken = const [],
    this.picked,
    this.onWord,
    this.onRing,
    this.onLine,
  });

  @override
  State<AyahInkView> createState() => _AyahInkViewState();
}

class _AyahInkViewState extends State<AyahInkView> with SingleTickerProviderStateMixin {
  late final AnimationController _glide;
  late final AppLifecycleListener _life;
  InkSheet? _sheet;
  Rect? _glowFrom;
  Rect? _glowTo;
  int? _line;

  @override
  void initState() {
    super.initState();
    _glide = AnimationController(vsync: this, duration: const Duration(milliseconds: 240), value: 1);
    _life = AppLifecycleListener(onResume: _redraw);
  }

  /// A picture can be lost while the app is away.
  void _redraw() => setState(() {
        _sheet?.dispose();
        _sheet = null;
      });

  @override
  void dispose() {
    _life.dispose();
    _glide.dispose();
    _sheet?.dispose();
    super.dispose();
  }

  Rect? get _glow =>
      _glowTo == null ? null : Rect.lerp(_glowFrom ?? _glowTo, _glowTo, Curves.easeOutCubic.transform(_glide.value));

  /// Moves the light under the words being recited.
  void _follow(InkLines lines) {
    final spoken = widget.spoken.where((i) => i >= 0 && i < widget.ink.words.length).toList();
    final to = spoken.isEmpty ? null : lines.around(spoken);
    if (to == _glowTo) return;
    final line = spoken.isEmpty ? null : lines.lineOf[spoken.first];
    // Within a line it glides. To another line it goes at once.
    _glowFrom = line != null && line == _line ? _glow : null;
    _glowTo = to;
    if (_glowFrom != null && Ambient.moves(context)) {
      _glide.forward(from: 0);
    } else {
      _glide.value = 1;
    }
    if (line == _line) return;
    _line = line;
    final tell = widget.onLine;
    if (line == null || tell == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = mounted ? context.findRenderObject() : null;
      if (box is RenderBox && box.hasSize) tell(box, to!);
    });
  }

  @override
  Widget build(BuildContext context) {
    final dense = MediaQuery.devicePixelRatioOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(builder: (context, box) {
      final lines = InkLines.set(
        widget.ink,
        width: box.maxWidth,
        size: widget.size,
        labels: widget.labels,
        labelStyle: DefaultTextStyle.of(context).style.merge(widget.labelStyle).copyWith(color: widget.colours.label),
        labelDirection: widget.labelDirection,
        scaler: scaler,
      );
      _follow(lines);
      final sheet = _sheet;
      if (sheet == null || !identical(sheet.ink, widget.ink) || sheet.wanted != widget.size * dense) {
        sheet?.dispose();
        _sheet = InkSheet.draw(widget.ink, widget.size * dense);
      }
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTapUp: widget.onWord == null && widget.onRing == null
            ? null
            : (tap) {
                if (lines.ringBox.inflate(10).contains(tap.localPosition)) return widget.onRing?.call();
                final word = lines.wordAt(tap.localPosition);
                if (word != null) widget.onWord?.call(word);
              },
        child: CustomPaint(
          size: Size(box.maxWidth, lines.height),
          painter: _InkPainter(
            ink: widget.ink,
            lines: lines,
            sheet: _sheet!,
            size: widget.size,
            dense: dense,
            colours: widget.colours,
            spoken: widget.spoken,
            picked: widget.picked,
            glow: () => _glow,
            glide: _glide,
          ),
        ),
      );
    });
  }
}

/// Where every word of an ayah goes.
class InkLines {
  /// For each word, the point its right edge and line's middle meet.
  final List<Offset> at;
  final List<int> lineOf;
  final List<Rect> boxes;
  final Offset ringAt;
  final Rect ringBox;
  final List<(TextPainter, Offset)> labels;
  final double height;

  const InkLines._(this.at, this.lineOf, this.boxes, this.ringAt, this.ringBox, this.labels, this.height);

  /// Room over and under the middle of a line, in the mushaf's measure.
  static const _over = 22.0;
  static const _under = 17.0;

  factory InkLines.set(
    AyahInk ink, {
    required double width,
    required double size,
    List<String>? labels,
    TextStyle labelStyle = const TextStyle(),
    TextDirection labelDirection = TextDirection.ltr,
    TextScaler scaler = TextScaler.noScaling,
  }) {
    // Words that share a meaning stay together.
    final cells = <_Cell>[];
    for (final (i, word) in ink.words.indexed) {
      final label = labels == null || i >= labels.length ? '' : labels[i].trim();
      if (labels != null && label.isEmpty && cells.isNotEmpty) {
        cells.last.words.add(i);
        cells.last.ink += (word.gap + word.width) * size;
        continue;
      }
      final cell = _Cell([i], word.width * size);
      if (label.isNotEmpty) {
        cell.label = TextPainter(
          text: TextSpan(text: label, style: labelStyle),
          textAlign: TextAlign.center,
          textDirection: labelDirection,
          textScaler: scaler,
          maxLines: 3,
          ellipsis: '…',
        );
      }
      cells.add(cell);
    }
    for (final cell in cells) {
      cell.label?.layout(maxWidth: min(width, max(cell.ink, 96)));
      cell.width = min(width, max(cell.ink, cell.label?.width ?? 0));
    }
    final spread = labels == null ? 1.6 * size : 12.0;
    double gapBefore(_Cell cell) => spread + (labels == null ? ink.words[cell.words.first].gap * size : 0);

    final ring = ink.ring.width * size;
    final ringGap = (ink.ring.gap + 1) * size + (labels == null ? 0 : 6);
    // The ring never starts a line by itself.
    final tail = ringGap + ring;
    final lines = _break(cells, width, gapBefore, tail, even: labels == null);

    final at = List.filled(ink.words.length, Offset.zero);
    final lineOf = List.filled(ink.words.length, 0);
    final boxes = List.filled(ink.words.length, Rect.zero);
    final written = <(TextPainter, Offset)>[];
    var ringAt = Offset.zero;
    var top = 0.0;
    for (final (n, line) in lines.indexed) {
      final last = n == lines.length - 1;
      final natural = line.fold(0.0, (sum, cell) => sum + cell.width) +
          line.skip(1).fold(0.0, (sum, cell) => sum + gapBefore(cell));
      // Full lines reach both edges, as in the mushaf, unless that would leave holes.
      final stretch = last || line.length < 2 || labels != null ? 0.0 : (width - natural) / (line.length - 1);
      final more = stretch > 15 * size ? 0.0 : max(0.0, stretch);
      final middle = top + _over * size;
      final foot = middle + _under * size;
      var x = width;
      var deepest = 0.0;
      for (final (c, cell) in line.indexed) {
        if (c > 0) x -= gapBefore(cell) + more;
        var right = x - (cell.width - cell.ink) / 2;
        for (final (w, i) in cell.words.indexed) {
          final word = ink.words[i];
          if (w > 0) right -= word.gap * size;
          at[i] = Offset(right, middle);
          lineOf[i] = n;
          boxes[i] = Rect.fromLTRB(right - word.width * size, top, right, foot);
          right -= word.width * size;
        }
        if (cell.label case final label?) {
          written.add((label, Offset(x - (cell.width + label.width) / 2, foot + 2)));
          deepest = max(deepest, label.height + 12);
        }
        x -= cell.width;
      }
      if (last) ringAt = Offset(max(ring, x - ringGap), middle);
      top = foot + deepest;
    }
    return InkLines._(
      at,
      lineOf,
      boxes,
      ringAt,
      Rect.fromLTRB(ringAt.dx - ring, ringAt.dy + ink.ring.top * size, ringAt.dx, ringAt.dy + ink.ring.bottom * size),
      written,
      top,
    );
  }

  /// Breaks an ayah into lines. When [even], it weighs every way to break it
  /// and takes the one that leaves the least space between words anywhere.
  static List<List<_Cell>> _break(List<_Cell> cells, double width, double Function(_Cell) gapBefore, double tail,
      {required bool even}) {
    final count = cells.length;
    final least = List.filled(count + 1, double.infinity);
    final next = List.filled(count, count);
    least[count] = 0;
    for (var from = count - 1; from >= 0; from--) {
      var used = 0.0;
      for (var to = from; to < count; to++) {
        used += cells[to].width + (to == from ? 0 : gapBefore(cells[to]));
        final last = to == count - 1;
        // A word wider than the page still gets a line.
        if (used + (last ? tail : 0) > width && to > from) break;
        final loose = max(0.0, width - used) / max(1, to - from);
        final cost = least[to + 1] +
            (!even
                ? (last ? 0 : 1)
                : last
                    ? 0
                    : loose * loose);
        // Without [even], fill each line before starting another.
        if (cost < least[from] || (!even && cost <= least[from])) {
          least[from] = cost;
          next[from] = to + 1;
        }
      }
    }
    return [for (var from = 0; from < count; from = next[from]) cells.sublist(from, next[from])];
  }

  int? wordAt(Offset point) {
    int? nearest;
    var least = 14.0;
    for (final (i, box) in boxes.indexed) {
      if (point.dy < box.top || point.dy > box.bottom + (labels.isEmpty ? 0 : 30)) continue;
      final away = max(0.0, max(box.left - point.dx, point.dx - box.right));
      if (away < least) {
        least = away;
        nearest = i;
      }
    }
    return nearest;
  }

  /// The box round [words] on the line of the first.
  Rect around(List<int> words) {
    final line = lineOf[words.first];
    return words.where((i) => lineOf[i] == line).map((i) => boxes[i]).reduce((a, b) => a.expandToInclude(b));
  }
}

class _Cell {
  final List<int> words;
  double ink;
  double width = 0;
  TextPainter? label;
  _Cell(this.words, this.ink);
}

/// The words of an ayah, then its ring and number, laid out in one white
/// picture to colour from.
class InkSheet {
  final AyahInk ink;

  /// The density asked for. A very long ayah may get less than that.
  final double wanted;
  final double density;
  final ui.Image image;
  final List<Rect> places;

  InkSheet._(this.ink, this.wanted, this.density, this.image, this.places);

  static const _space = 2.0;
  static const _most = 9e6;

  static InkSheet draw(AyahInk ink, double wanted) {
    final parts = [...ink.words, ink.ring, ink.number];
    var density = wanted;
    (List<Rect>, Size) lay() {
      final widest = parts.map((p) => p.width).reduce(max) * density + _space * 2;
      final area = parts.fold(0.0, (sum, p) => sum + p.width * (p.bottom - p.top)) * density * density;
      final width = max(widest, min(2048.0, sqrt(area) * 1.5)).ceilToDouble();
      final places = <Rect>[];
      var x = _space, y = _space, row = 0.0;
      for (final part in parts) {
        final w = (part.width * density).ceilToDouble() + 2;
        final h = ((part.bottom - part.top) * density).ceilToDouble() + 2;
        if (x + w > width && x > _space) {
          x = _space;
          y += row + _space;
          row = 0;
        }
        places.add(Rect.fromLTWH(x, y, w, h));
        x += w + _space;
        row = max(row, h);
      }
      return (places, Size(width, y + row + _space));
    }

    var (places, size) = lay();
    final area = size.width * size.height;
    if (area > _most) {
      density *= sqrt(_most / area) * 0.96;
      (places, size) = lay();
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final white = Paint()..color = Colors.white;
    final zoom = density * ink.scale;
    for (final (i, part) in parts.indexed) {
      canvas.save();
      canvas.translate(places[i].left + 1, places[i].top + 1);
      canvas.scale(zoom);
      canvas.translate(-part.box.left, -part.box.top);
      for (final path in part.paths) {
        canvas.drawPath(path, white);
      }
      canvas.restore();
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(size.width.ceil(), size.height.ceil());
    picture.dispose();
    return InkSheet._(ink, wanted, density, image, places);
  }

  void dispose() => image.dispose();
}

class _InkPainter extends CustomPainter {
  final AyahInk ink;
  final InkLines lines;
  final InkSheet sheet;
  final double size;
  final double dense;
  final InkColours colours;
  final List<int> spoken;
  final int? picked;
  final Rect? Function() glow;

  _InkPainter({
    required this.ink,
    required this.lines,
    required this.sheet,
    required this.size,
    required this.dense,
    required this.colours,
    required this.spoken,
    required this.picked,
    required this.glow,
    required Animation<double> glide,
  }) : super(repaint: glide);

  @override
  void paint(Canvas canvas, Size _) {
    final light = glow();
    if (light != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(light.inflate(4), const Radius.circular(18)),
        Paint()
          ..color = Aura.needle.withValues(alpha: 0.34)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }
    if (picked case final word? when word < lines.boxes.length) {
      canvas.drawRSuperellipse(
        RSuperellipse.fromRectAndRadius(
          Rect.fromLTRB(lines.boxes[word].left - 5, lines.boxes[word].top + size, lines.boxes[word].right + 5,
              lines.boxes[word].bottom),
          const Radius.circular(14),
        ),
        Paint()..color = colours.ring.withValues(alpha: 0.22),
      );
    }

    final parts = [...ink.words, ink.ring, ink.number];
    final heard = spoken.isEmpty ? parts.length : spoken.reduce(min);
    final zoom = size / sheet.density;
    double crisp(double v) => (v * dense).roundToDouble() / dense;
    canvas.drawAtlas(
      sheet.image,
      [
        for (final (i, part) in parts.indexed)
          () {
            final at = i < ink.words.length ? lines.at[i] : lines.ringAt;
            return RSTransform(
              zoom,
              0,
              crisp(at.dx - part.width * size) - zoom,
              crisp(at.dy + part.top * size) - zoom,
            );
          }(),
      ],
      sheet.places,
      [
        for (var i = 0; i < parts.length; i++)
          i == ink.words.length
              ? colours.ring
              : i > ink.words.length
                  ? colours.text
                  : spoken.contains(i)
                      ? Aura.needle
                      : i < heard
                          ? colours.text
                          : colours.waiting,
      ],
      BlendMode.modulate,
      null,
      Paint()..filterQuality = zoom * dense == 1 ? FilterQuality.none : FilterQuality.medium,
    );
    for (final (label, at) in lines.labels) {
      label.paint(canvas, at);
    }
  }

  @override
  bool shouldRepaint(_InkPainter old) => true;
}

/// A heading of the mushaf, as large as fits.
class HeadingInkView extends StatelessWidget {
  final HeadingInk ink;
  final Color color;
  const HeadingInkView({super.key, required this.ink, required this.color});

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: ink.box.width / ink.box.height,
        child: RepaintBoundary(child: CustomPaint(painter: _HeadingPainter(ink, color))),
      );
}

class _HeadingPainter extends CustomPainter {
  final HeadingInk ink;
  final Color color;
  const _HeadingPainter(this.ink, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / ink.box.width);
    canvas.translate(-ink.box.left, -ink.box.top);
    final paint = Paint()..color = color;
    for (final path in ink.paths) {
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_HeadingPainter old) => old.ink != ink || old.color != color;
}

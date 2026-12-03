import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'theme.dart';

/// A number inside the eight-pointed star of the rub el-hizb: the marker for surahs, juz and
/// ayat everywhere in the app.
class StarNumber extends StatelessWidget {
  const StarNumber(
    this.number, {
    this.size = 44,
    this.filled = false,
    super.key,
  });

  final int number;
  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = context.muslimn;
    final text = theme.number(number);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _StarPainter(
              color: filled ? c.focus : c.muted.withValues(alpha: 0.85),
              fill: filled ? c.primary.withValues(alpha: 0.3) : null,
            ),
          ),
          Text(
            text,
            maxLines: 1,
            style: theme.type.label.copyWith(
              fontSize: text.length > 2 ? size * 0.30 : size * 0.38,
              height: 1.1,
              fontWeight: FontWeight.w300,
              color: c.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// The ayah-end ornament: a hairline ring around the ayah number, sized to sit in a line of
/// Quran text.
class AyahMark extends StatelessWidget {
  const AyahMark(
    this.number, {
    required this.fontSize,
    this.selected = false,
    super.key,
  });

  final int number;
  final double fontSize;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = context.muslimn;
    final d = fontSize * 1.18;
    final text = theme.number(number);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: fontSize * 0.14),
      child: SizedBox.square(
        dimension: d,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: CircleBorder(
              side: BorderSide(
                color: c.muted.withValues(alpha: 0.75),
                width: 0.8,
              ),
            ),
            color: selected ? c.primary.withValues(alpha: 0.55) : null,
          ),
          child: Center(
            child: Text(
              text,
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: theme.type.label.copyWith(
                fontSize: text.length > 2 ? d * 0.30 : d * 0.40,
                height: 1.1,
                fontWeight: FontWeight.w300,
                color: c.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An eight-pointed star outline: two squares turned against each other, drawn as one path so
/// nothing crosses the number in the middle.
class _StarPainter extends CustomPainter {
  _StarPainter({required this.color, this.fill});

  final Color color;
  final Color? fill;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outer = size.width / 2 - 1;
    final inner = outer * 0.765;
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final radius = i.isEven ? outer : inner;
      final angle = i * math.pi / 8 - math.pi / 2;
      final point = center + Offset(math.cos(angle), math.sin(angle)) * radius;
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    path.close();
    if (fill != null) canvas.drawPath(path, Paint()..color = fill!);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width / 44 * 0.9
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_StarPainter old) =>
      old.color != color || old.fill != fill;
}

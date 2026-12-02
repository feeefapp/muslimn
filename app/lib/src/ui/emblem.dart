import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'theme.dart';

/// Deen's mark: concentric hairline circles around an eight-pointed star (two squares turned
/// against each other), the geometry of the rub el-hizb. Drawn, not an image, so it follows the
/// palette and stays sharp at any size.
class DeenEmblem extends StatelessWidget {
  const DeenEmblem({this.size = 220, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _EmblemPainter(ink: c.ink, primary: c.primary, dark: c.isDark),
      ),
    );
  }
}

class _EmblemPainter extends CustomPainter {
  _EmblemPainter({
    required this.ink,
    required this.primary,
    required this.dark,
  });

  final Color ink;
  final Color primary;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2;
    final hair = size.width / 220 * 0.9;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = hair
      ..color = ink.withValues(alpha: 0.55)
      ..isAntiAlias = true;
    final faint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = hair
      ..color = ink.withValues(alpha: 0.22);

    // A soft glow behind the star.
    canvas.drawCircle(
      center,
      r * 0.62,
      Paint()
        ..shader = RadialGradient(
          colors: [
            primary.withValues(alpha: dark ? 0.34 : 0.42),
            primary.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r * 0.62)),
    );

    canvas.drawCircle(center, r * 0.98, faint);
    canvas.drawCircle(center, r * 0.80, faint);
    canvas.drawCircle(center, r * 0.62, line);

    // Eight-pointed star: square and the same square turned 45 degrees, inscribed in r * 0.62.
    final starR = r * 0.62;
    for (final turn in [math.pi / 4, 0.0]) {
      final path = Path();
      for (var i = 0; i < 4; i++) {
        final a = turn + i * math.pi / 2 - math.pi / 4;
        final p = center + Offset(math.cos(a), math.sin(a)) * starR;
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
      canvas.drawPath(path, line);
    }

    // Inner octagon where the two squares cross, and the centre point.
    final inner = starR * math.cos(math.pi / 4) / math.cos(math.pi / 8) * 0.78;
    final octagon = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 - math.pi / 8;
      final p = center + Offset(math.cos(a), math.sin(a)) * inner;
      i == 0 ? octagon.moveTo(p.dx, p.dy) : octagon.lineTo(p.dx, p.dy);
    }
    octagon.close();
    canvas.drawPath(octagon, faint);
    canvas.drawCircle(center, hair * 2.2, Paint()..color = primary);

    // Tiny ticks on the outer ring, one per 15 degrees.
    for (var i = 0; i < 24; i++) {
      final a = i * math.pi / 12;
      final major = i % 6 == 0;
      final from = center + Offset(math.cos(a), math.sin(a)) * (r * 0.98);
      final to =
          center +
          Offset(math.cos(a), math.sin(a)) * (r * (major ? 0.90 : 0.94));
      canvas.drawLine(from, to, major ? line : faint);
    }
  }

  @override
  bool shouldRepaint(_EmblemPainter old) =>
      old.ink != ink || old.primary != primary || old.dark != dark;
}

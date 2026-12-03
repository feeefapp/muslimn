import 'dart:math' as math;

import 'package:muslimn_design/muslimn_design.dart';
import 'package:flutter/widgets.dart';

import 'theme.dart';

/// The app's mark: the letter meem with its tanwin, مٌ (the first letter of the name مسلمٌ), in the
/// compass rings the app grew from: two hairline circles, a ring of ticks and a soft glow of the
/// primary colour. The letter is text in Deen Sans, the rings are drawn, so both follow the palette
/// and stay sharp at any size.
class MuslimnEmblem extends StatelessWidget {
  const MuslimnEmblem({this.size = 220, super.key});

  final double size;

  /// The mark itself: a meem carrying the tanwin damma.
  static const mark = 'مٌ';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _RingsPainter(
              ink: c.ink,
              primary: c.primary,
              dark: c.isDark,
            ),
          ),
          Text(
            mark,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: MuslimnFonts.ui,
              package: MuslimnFonts.package,
              fontWeight: FontWeight.w500,
              fontSize: size * 0.5,
              height: 1,
              letterSpacing: 0,
              color: c.isDark ? c.ink : c.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _RingsPainter extends CustomPainter {
  _RingsPainter({required this.ink, required this.primary, required this.dark});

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
      ..color = ink.withValues(alpha: 0.5)
      ..isAntiAlias = true;
    final faint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = hair
      ..color = ink.withValues(alpha: 0.2);

    // A soft glow behind the letter.
    canvas.drawCircle(
      center,
      r * 0.74,
      Paint()
        ..shader = RadialGradient(
          colors: [
            primary.withValues(alpha: dark ? 0.38 : 0.34),
            primary.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r * 0.74)),
    );

    canvas.drawCircle(center, r * 0.98, faint);
    canvas.drawCircle(center, r * 0.80, faint);
    canvas.drawCircle(center, r * 0.64, line);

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
  bool shouldRepaint(_RingsPainter old) =>
      old.ink != ink || old.primary != primary || old.dark != dark;
}

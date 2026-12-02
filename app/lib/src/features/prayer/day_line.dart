import 'package:flutter/widgets.dart';

import '../../data/models.dart';
import '../../data/prayer_service.dart';
import '../../ui/theme.dart';

/// A hairline of the day from Fajr to Isha: a tick for each time, the part already passed filled,
/// and a dot at the current moment. Paints no background of its own, so it sits on glass.
class DayLine extends StatelessWidget {
  const DayLine({required this.day, required this.now, super.key});

  final PrayerDay day;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return SizedBox(
      height: 22,
      width: double.infinity,
      child: CustomPaint(
        painter: _DayLinePainter(
          fractions: _fractions(),
          progress: _progress(),
          ink: c.ink,
          primary: c.focus,
          dot: c.primary,
          rtl: rtl,
        ),
      ),
    );
  }

  double _span(DateTime t) =>
      t.difference(day[Prayer.fajr]).inSeconds /
      day[Prayer.isha].difference(day[Prayer.fajr]).inSeconds;

  List<double> _fractions() => [for (final p in Prayer.values) _span(day[p])];

  double _progress() => _span(now).clamp(0.0, 1.0);
}

class _DayLinePainter extends CustomPainter {
  _DayLinePainter({
    required this.fractions,
    required this.progress,
    required this.ink,
    required this.primary,
    required this.dot,
    required this.rtl,
  });

  final bool rtl;
  final List<double> fractions;
  final double progress;
  final Color ink;
  final Color primary;
  final Color dot;

  @override
  void paint(Canvas canvas, Size size) {
    double x(double f) => rtl ? size.width * (1 - f) : size.width * f;
    final y = size.height / 2;
    final base = Paint()
      ..color = ink.withValues(alpha: 0.18)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, y), Offset(size.width, y), base);
    canvas.drawLine(
      Offset(x(0), y),
      Offset(x(progress), y),
      Paint()
        ..color = primary
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
    for (final f in fractions) {
      final passed = f <= progress;
      canvas.drawLine(
        Offset(x(f), y - 5),
        Offset(x(f), y + 5),
        Paint()
          ..color = passed ? primary : ink.withValues(alpha: 0.35)
          ..strokeWidth = 1,
      );
    }
    canvas.drawCircle(Offset(x(progress), y), 5, Paint()..color = dot);
    canvas.drawCircle(
      Offset(x(progress), y),
      5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = primary,
    );
  }

  @override
  bool shouldRepaint(_DayLinePainter old) =>
      old.progress != progress ||
      old.ink != ink ||
      old.primary != primary ||
      old.dot != dot ||
      old.rtl != rtl;
}

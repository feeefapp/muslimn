import 'dart:math' as math;

import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../data/models.dart';
import '../../ui/format.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';
import '../places/place_picker.dart';

/// The direction of the Kaaba from the chosen place, on a compass dial. With a heading source
/// the dial turns with the phone and tells you when you face the qibla; without one the dial
/// stays north-up and says which way to face.
class QiblaScreen extends StatelessWidget {
  const QiblaScreen({this.heading, super.key});

  /// Overrides the heading from [Services.headings]; tests and screenshots use it.
  final double? heading;

  @override
  Widget build(BuildContext context) {
    final services = context.services;
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: services.settings,
      builder: (context, _) {
        final place = services.settings.place;
        return MuslimnPage(
          title: l10n.qiblaTitle,
          trailing: place == null
              ? null
              : ui.ToolbarGroup(
                  label: l10n.changePlace,
                  children: [
                    ui.IconButton(
                      variant: ui.ButtonVariant.text,
                      appearance: ui.ButtonAppearance.toolbar,
                      ariaLabel: l10n.changePlace,
                      icon: const Icon(DeenIcons.location),
                      onClick: () => context.push(const PlacePickerScreen()),
                    ),
                  ],
                ),
          child: place == null
              ? const SizedBox.shrink()
              : _QiblaBody(place: place, fixedHeading: heading),
        );
      },
    );
  }
}

class _QiblaBody extends StatelessWidget {
  const _QiblaBody({required this.place, required this.fixedHeading});

  final Place place;
  final double? fixedHeading;

  @override
  Widget build(BuildContext context) {
    final services = context.services;
    final qibla = services.prayer.qibla(place, services.now());
    final stream = services.headings;

    Widget content(double? heading) =>
        _QiblaContent(qibla: qibla, heading: heading);

    if (fixedHeading != null || stream == null) return content(fixedHeading);
    return StreamBuilder<double>(
      stream: stream,
      builder: (context, snapshot) => content(snapshot.data),
    );
  }
}

class _QiblaContent extends StatelessWidget {
  const _QiblaContent({required this.qibla, required this.heading});

  final Qibla qibla;
  final double? heading;

  /// How close to the qibla counts as facing it.
  static const double tolerance = 3;

  static String _direction(BuildContext context, double bearing) {
    final l10n = context.l10n;
    final names = [
      l10n.dirN,
      l10n.dirNE,
      l10n.dirE,
      l10n.dirSE,
      l10n.dirS,
      l10n.dirSW,
      l10n.dirW,
      l10n.dirNW,
    ];
    return names[((bearing % 360) / 45).round() % 8];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    final type = context.type;
    final muslimn = context.muslimn;
    final live = heading != null;
    final offBy = live ? _signedDelta(qibla.magneticBearing, heading!) : null;
    final aligned = offBy != null && offBy.abs() <= tolerance;
    final bearingText = context.degrees(qibla.bearing.round());
    final km = muslimn.digits(_grouped(qibla.distanceKm.round()));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          aligned ? l10n.qiblaAligned : l10n.qiblaBearing(bearingText),
          textAlign: TextAlign.center,
          style: type.display.copyWith(
            fontSize: type.lang.isArabic ? 44 : 40,
            color: aligned ? c.success : c.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          live
              ? l10n.qiblaTurnHint
              : l10n.qiblaNoSensor(_direction(context, qibla.bearing)),
          textAlign: TextAlign.center,
          style: type.bodySmall.copyWith(color: c.muted),
        ),
        const SizedBox(height: 20),
        Center(
          child: CompassDial(
            size: math.min(MediaQuery.sizeOf(context).width - 40, 340),
            heading: heading ?? 0,
            qiblaBearing: live ? qibla.magneticBearing : qibla.bearing,
            aligned: aligned,
            live: live,
          ),
        ),
        const SizedBox(height: 28),
        ui.ListSection(
          children: [
            ui.ListRow(
              leading: const Icon(DeenIcons.kaaba),
              title: Text(l10n.qiblaDistance(km).replaceAll('  ', ' ')),
            ),
            ui.ListRow(
              leading: const Icon(DeenIcons.globe),
              title: Text(l10n.qiblaFromTrueNorth),
              subtitle: Text(
                l10n.qiblaMagnetic(
                  context.degrees(qibla.magneticBearing.round()),
                  context.degrees(qibla.declination, signed: true),
                ),
              ),
              subtitleWrap: true,
            ),
          ],
        ),
      ],
    );
  }

  /// `target - current` folded into -180..180.
  static double _signedDelta(double target, double current) =>
      ((target - current + 540) % 360) - 180;

  /// 3645 -> "3 645" with a thin space, whichever digits are used.
  static String _grouped(int n) {
    final s = n.toString();
    final out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) out.write(' ');
      out.write(s[i]);
    }
    return out.toString();
  }
}

/// A compass rose with a Kaaba needle on a kit glass plate. The dial turns by `-heading` so the
/// top always points where the phone points; the needle sits at the qibla's bearing on the dial.
class CompassDial extends StatelessWidget {
  const CompassDial({
    required this.size,
    required this.heading,
    required this.qiblaBearing,
    required this.aligned,
    this.live = true,
    super.key,
  });

  final double size;
  final bool live;
  final double heading;
  final double qiblaBearing;
  final bool aligned;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = context.type;
    final l10n = context.l10n;
    final turn = -heading * math.pi / 180;
    final needle = qiblaBearing * math.pi / 180;
    final accent = aligned ? c.success : c.focus;
    // The glass group keeps a 1px border of its own, so the dial inside is two pixels smaller.
    final inner = size - 2;

    Widget letter(String text, double degrees, {bool north = false}) {
      final angle = degrees * math.pi / 180;
      return Transform.rotate(
        angle: angle,
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: EdgeInsets.only(top: inner * 0.085),
            child: Transform.rotate(
              angle: -(angle + turn),
              child: Text(
                text,
                style: type.label.copyWith(
                  fontSize: type.lang.isArabic ? 17 : 15,
                  color: north ? c.danger : c.ink,
                  fontWeight: north ? FontWeight.w500 : FontWeight.w300,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // A green halo around the plate while you face the qibla.
          if (aligned)
            CustomPaint(
              size: Size.square(size),
              painter: _HaloPainter(color: c.primary.withValues(alpha: 0.55)),
            ),
          ui.GlassGroup(
            label: l10n.qiblaTitle,
            radius: size / 2,
            child: Transform.rotate(
              angle: turn,
              child: SizedBox.square(
                dimension: inner,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: Size.square(inner),
                      painter: _DialPainter(
                        ink: c.ink,
                        line: c.line,
                        danger: c.danger,
                      ),
                    ),
                    letter(l10n.compassN, 0, north: true),
                    letter(l10n.compassE, 90),
                    letter(l10n.compassS, 180),
                    letter(l10n.compassW, 270),
                    // The qibla needle with the Kaaba at its tip.
                    Transform.rotate(
                      angle: needle,
                      child: SizedBox.square(
                        dimension: inner,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CustomPaint(
                              size: Size.square(inner),
                              painter: _NeedlePainter(color: accent),
                            ),
                            Align(
                              alignment: Alignment.topCenter,
                              child: Padding(
                                padding: EdgeInsets.only(top: inner * 0.17),
                                child: Transform.rotate(
                                  angle: -(needle + turn),
                                  child: DecoratedBox(
                                    decoration: ShapeDecoration(
                                      shape: const CircleBorder(),
                                      color: aligned ? c.primary : c.surface,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(5),
                                      child: Icon(
                                        DeenIcons.kaaba,
                                        size: 32,
                                        color: accent,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // The device's own direction: a fixed pointer at the top, only with a live heading.
          if (live)
            Align(
              alignment: Alignment.topCenter,
              child: CustomPaint(
                size: const Size(14, 10),
                painter: _PointerPainter(color: accent),
              ),
            ),
        ],
      ),
    );
  }
}

/// A soft ring of [color] just outside the plate; nothing inside it, so the glass stays clear.
class _HaloPainter extends CustomPainter {
  _HaloPainter({required this.color});

  final Color color;

  static const double reach = 26;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2;
    final outer = r + reach;
    final clear = color.withValues(alpha: 0);
    canvas.drawCircle(
      center,
      outer,
      Paint()
        ..shader = RadialGradient(
          colors: [clear, clear, color, clear],
          stops: [0, (r - 2) / outer, r / outer, 1],
        ).createShader(Rect.fromCircle(center: center, radius: outer)),
    );
  }

  @override
  bool shouldRepaint(_HaloPainter old) => old.color != color;
}

class _DialPainter extends CustomPainter {
  _DialPainter({required this.ink, required this.line, required this.danger});

  final Color ink;
  final Color line;
  final Color danger;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2;
    final hair = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = ink.withValues(alpha: 0.22);
    canvas.drawCircle(center, r - 2, hair..color = line);
    canvas.drawCircle(
      center,
      r * 0.60,
      hair..color = ink.withValues(alpha: 0.12),
    );
    for (var deg = 0; deg < 360; deg += 5) {
      final major = deg % 90 == 0;
      final medium = deg % 30 == 0;
      final angle = (deg - 90) * math.pi / 180;
      final outer = r - 6;
      final inner = outer - (major ? 12 : (medium ? 9 : 5));
      final paint = Paint()
        ..strokeWidth = major ? 1.4 : 1
        ..color = deg == 0
            ? danger
            : ink.withValues(alpha: major ? 0.8 : (medium ? 0.5 : 0.28));
      canvas.drawLine(
        center + Offset(math.cos(angle), math.sin(angle)) * outer,
        center + Offset(math.cos(angle), math.sin(angle)) * inner,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DialPainter old) => old.ink != ink || old.line != line;
}

class _NeedlePainter extends CustomPainter {
  _NeedlePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final tip = Offset(center.dx, size.height * 0.30);
    canvas.drawLine(
      center,
      tip,
      Paint()
        ..color = color
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(center, 6, Paint()..color = color);
    canvas.drawCircle(center, 2.4, Paint()..color = const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(_NeedlePainter old) => old.color != color;
}

class _PointerPainter extends CustomPainter {
  _PointerPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PointerPainter old) => old.color != color;
}

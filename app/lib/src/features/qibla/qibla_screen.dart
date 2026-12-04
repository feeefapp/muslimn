import 'dart:async';
import 'dart:math' as math;

import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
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

class _QiblaBody extends StatefulWidget {
  const _QiblaBody({required this.place, required this.fixedHeading});

  final Place place;
  final double? fixedHeading;

  @override
  State<_QiblaBody> createState() => _QiblaBodyState();
}

/// Owns the live heading. The sensor only sets a target; a ticker eases the dial toward it every
/// frame, so the dial moves at the display's rate whatever the sensor's. Only the dial's rotation
/// changes per frame (through [_heading]); the screen itself rebuilds when "aligned" or the
/// closeness step changes, which is a few times per sweep.
class _QiblaBodyState extends State<_QiblaBody>
    with SingleTickerProviderStateMixin {
  /// How close to the qibla counts as facing it, and how far you must stray to lose it.
  static const double enter = 3;
  static const double leave = 6;

  final ValueNotifier<double> _heading = ValueNotifier(0);
  late final Ticker _ticker;
  StreamSubscription<double>? _sub;
  double? _target;
  Duration _last = Duration.zero;
  bool _aligned = false;
  int _step = 0; // 0..4, how near the qibla in 5 bands, for the Kaaba's growth
  int _near = 0; // haptic bands entered: 0 far, 1 within 15 degrees, 2 within 8
  late Qibla _qibla;
  bool _live = false;

  double get _qiblaBearing => _qibla.magneticBearing;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    final fixed = widget.fixedHeading;
    if (fixed != null) {
      _heading.value = fixed;
      _target = fixed;
      _live = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = context.services;
    _qibla = services.prayer.qibla(widget.place, services.now());
    if (_sub == null && widget.fixedHeading == null) {
      final stream = services.headings;
      if (stream != null) {
        _sub = stream.listen((h) {
          _target = h;
          if (!_live) {
            _heading.value =
                h; // the first reading snaps, so the dial never sweeps from 0
            _live = true;
            _refresh(h);
          }
          if (!_ticker.isActive) {
            _last = Duration.zero;
            _ticker.start();
          }
        });
      }
    }
    if (_live) _refresh(_heading.value, notify: false);
  }

  void _tick(Duration elapsed) {
    final target = _target;
    if (target == null) return;
    final dt = _last == Duration.zero
        ? 1 / 60
        : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    final current = _heading.value;
    final delta = _signedDelta(target, current);
    if (delta.abs() < 0.02) {
      _heading.value = target;
      _ticker.stop();
      _refresh(target);
      return;
    }
    // Exponential ease: covers ~90% of the gap in 120 ms, the same at any frame rate.
    final next = (current + delta * (1 - math.exp(-dt * 19)) + 360) % 360;
    _heading.value = next;
    _refresh(next);
  }

  /// Updates the discrete state (aligned, closeness) and the haptics from a heading.
  void _refresh(double heading, {bool notify = true}) {
    final off = _signedDelta(_qiblaBearing, heading).abs();
    final aligned = _aligned ? off <= leave : off <= enter;
    final step = off >= 40 ? 0 : (4 - (off / 10).floor()).clamp(0, 4);
    final near = off <= 8 ? 2 : (off <= 15 ? 1 : 0);
    if (notify) {
      if (aligned && !_aligned) {
        HapticFeedback.heavyImpact();
      } else if (!aligned && near > _near) {
        HapticFeedback.selectionClick();
      }
    }
    _near = near;
    if (aligned != _aligned || step != _step || !_liveShown) {
      _aligned = aligned;
      _step = step;
      _liveShown = true;
      if (notify && mounted) setState(() {});
    }
  }

  bool _liveShown = false;

  @override
  void dispose() {
    _sub?.cancel();
    _ticker.dispose();
    _heading.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _QiblaContent(
      qibla: _qibla,
      live: _live,
      heading: _heading,
      aligned: _live && _aligned,
      closeness: _live ? _step / 4 : 0,
    );
  }
}

class _QiblaContent extends StatelessWidget {
  const _QiblaContent({
    required this.qibla,
    required this.live,
    required this.heading,
    required this.aligned,
    required this.closeness,
  });

  final Qibla qibla;
  final bool live;
  final ValueListenable<double> heading;
  final bool aligned;

  /// 0 far from the qibla .. 1 on it, in quarter steps.
  final double closeness;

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
            headingListenable: heading,
            qiblaBearing: live ? qibla.magneticBearing : qibla.bearing,
            aligned: aligned,
            closeness: closeness,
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

/// `target - current` folded into -180..180.
double _signedDelta(double target, double current) =>
    ((target - current + 540) % 360) - 180;

/// A compass rose with a Kaaba needle on a kit glass plate. The dial turns by `-heading` so the
/// top always points where the phone points; the needle sits at the qibla's bearing on the dial.
///
/// The heading is a listenable: only the rotation transforms listen to it, so turning the phone
/// repaints the dial without rebuilding anything. [closeness] (0 far .. 1 on it) swells the Kaaba,
/// and [aligned] adds the halo and a pulse that plays once on arrival.
class CompassDial extends StatefulWidget {
  CompassDial({
    required this.size,
    double heading = 0,
    ValueListenable<double>? headingListenable,
    required this.qiblaBearing,
    required this.aligned,
    this.closeness = 0,
    this.live = true,
    super.key,
  }) : headingListenable = headingListenable ?? AlwaysStoppedAnimation(heading);

  final double size;
  final bool live;
  final ValueListenable<double> headingListenable;
  final double qiblaBearing;
  final bool aligned;
  final double closeness;

  @override
  State<CompassDial> createState() => _CompassDialState();
}

class _CompassDialState extends State<CompassDial>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.aligned) _pulse.forward(from: 0.6);
  }

  @override
  void didUpdateWidget(CompassDial old) {
    super.didUpdateWidget(old);
    if (widget.aligned && !old.aligned) _pulse.forward(from: 0);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = context.type;
    final l10n = context.l10n;
    final size = widget.size;
    final aligned = widget.aligned;
    final turn = widget.headingListenable;
    final needle = widget.qiblaBearing * math.pi / 180;
    final accent = aligned ? c.success : c.focus;
    // The glass group keeps a 1px border of its own, so the dial inside is two pixels smaller.
    final inner = size - 2;

    /// Keeps [child] upright while the dial turns by `-heading` and the child sits [offset] radians
    /// round the dial.
    Widget upright(double offset, Widget child) =>
        ValueListenableBuilder<double>(
          valueListenable: turn,
          child: child,
          builder: (context, heading, child) => Transform.rotate(
            angle: -(offset - heading * math.pi / 180),
            child: child,
          ),
        );

    Widget letter(String text, double degrees, {bool north = false}) {
      final angle = degrees * math.pi / 180;
      return Transform.rotate(
        angle: angle,
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: EdgeInsets.only(top: inner * 0.085),
            child: upright(
              angle,
              Text(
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

    // The Kaaba grows as you come within 40 degrees of the qibla and settles when you face it.
    final grow = 1 + 0.38 * widget.closeness;

    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // A halo around the plate while you face the qibla, and a ring that opens once on arrival.
          AnimatedOpacity(
            opacity: aligned ? 1 : 0,
            duration: const Duration(milliseconds: 280),
            child: CustomPaint(
              size: Size.square(size),
              painter: _HaloPainter(color: c.primary.withValues(alpha: 0.55)),
            ),
          ),
          AnimatedBuilder(
            animation: _pulse,
            builder: (context, _) => _pulse.isDismissed
                ? const SizedBox.shrink()
                : CustomPaint(
                    size: Size.square(size),
                    painter: _PulsePainter(
                      t: Curves.easeOutCubic.transform(_pulse.value),
                      color: c.success,
                    ),
                  ),
          ),
          RepaintBoundary(
            child: ui.GlassGroup(
              label: l10n.qiblaTitle,
              radius: size / 2,
              child: ValueListenableBuilder<double>(
                valueListenable: turn,
                // Built once per aligned/closeness change, never per frame.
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
                                  child: upright(
                                    needle,
                                    AnimatedScale(
                                      scale: grow,
                                      duration: const Duration(
                                        milliseconds: 220,
                                      ),
                                      curve: Curves.easeOutBack,
                                      child: DecoratedBox(
                                        decoration: ShapeDecoration(
                                          shape: const CircleBorder(),
                                          color: aligned
                                              ? c.primary
                                              : c.surface,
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
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                builder: (context, heading, child) => Transform.rotate(
                  angle: -heading * math.pi / 180,
                  child: child,
                ),
              ),
            ),
          ),
          // The device's own direction: a fixed pointer at the top, only with a live heading.
          if (widget.live)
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

/// One ring opening outward from the plate and fading, played when the qibla is reached.
class _PulsePainter extends CustomPainter {
  _PulsePainter({required this.t, required this.color});

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    canvas.drawCircle(
      size.center(Offset.zero),
      r * (1 + 0.22 * t),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * (1 - t) + 0.5
        ..color = color.withValues(alpha: 0.7 * (1 - t)),
    );
  }

  @override
  bool shouldRepaint(_PulsePainter old) => old.t != t || old.color != color;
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

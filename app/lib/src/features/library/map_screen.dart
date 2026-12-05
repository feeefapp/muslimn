import 'dart:async';
import 'dart:math' as math;

import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../data/map_repository.dart';
import '../../ui/format.dart';
import '../../ui/kit.dart';
import '../../ui/theme.dart';

const _minZoom = 4.0;
const _maxZoom = 15.0;

/// Web Mercator on the unit square: x and y run 0..1 over the world.
double _mx(double lon) => (lon + 180) / 360;
double _my(double lat) {
  final s = math.sin(lat.clamp(-85.0, 85.0) * math.pi / 180);
  return 0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi);
}

double _lon(double x) => x * 360 - 180;
double _lat(double y) =>
    math.atan(_sinh(math.pi * (1 - 2 * y))) * 180 / math.pi;
double _sinh(double v) => (math.exp(v) - math.exp(-v)) / 2;

class _Road {
  const _Road(this.kind, this.path);
  final int kind;
  final Path path;
}

class _Label {
  const _Label(this.kind, this.x, this.y, this.text);
  final int kind;
  final double x;
  final double y;
  final String text;
}

/// The offline map: main roads, coast, towns and the mosques around, drawn from the pack with a
/// Mercator painter. Pan, pinch, scroll and the buttons zoom; nothing touches the network.
class MapScreen extends StatelessWidget {
  const MapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final height = (MediaQuery.sizeOf(context).height * 0.62).clamp(
      380.0,
      720.0,
    );
    return MuslimnPage(
      title: l10n.mapTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          SizedBox(
            height: height,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: const OfflineMap(),
            ),
          ),
          Text(l10n.mapNote, style: context.type.caption),
        ],
      ),
    );
  }
}

/// The map itself; it fills the space it is given.
class OfflineMap extends StatefulWidget {
  const OfflineMap({super.key});

  @override
  State<OfflineMap> createState() => _OfflineMapState();
}

class _OfflineMapState extends State<OfflineMap> {
  // Algeria, until a city is chosen.
  double _cx = _mx(2.6);
  double _cy = _my(28.0);
  double _zoom = 5;
  Size _size = Size.zero;
  bool _started = false;

  final Map<int, Offset> _pointers = {};
  double _lastPanZoomScale = 1;
  Timer? _settle;

  List<_Road> _roads = const [];
  List<Path> _coast = const [];
  List<_Label> _labels = const [];
  List<(double, double)> _mosques = const [];

  @override
  void dispose() {
    _settle?.cancel();
    super.dispose();
  }

  double get _scale => 256 * math.pow(2, _zoom).toDouble();

  void _start() {
    if (_started) return;
    _started = true;
    final place = context.services.settings.place;
    if (place != null) {
      _cx = _mx(place.longitude);
      _cy = _my(place.latitude);
      _zoom = 11;
    }
    _load();
  }

  void _recenter() {
    final place = context.services.settings.place;
    if (place == null) return;
    setState(() {
      _cx = _mx(place.longitude);
      _cy = _my(place.latitude);
      _zoom = 11;
    });
    _load();
  }

  void _zoomAt(Offset focal, double zoom) {
    final next = zoom.clamp(_minZoom, _maxZoom);
    final before = _scale;
    final wx = _cx + (focal.dx - _size.width / 2) / before;
    final wy = _cy + (focal.dy - _size.height / 2) / before;
    _zoom = next;
    final after = _scale;
    _cx = wx - (focal.dx - _size.width / 2) / after;
    _cy = wy - (focal.dy - _size.height / 2) / after;
  }

  void _pan(Offset delta) {
    _cx -= delta.dx / _scale;
    _cy = (_cy - delta.dy / _scale).clamp(0.02, 0.98);
  }

  void _later() {
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 160), _load);
  }

  /// Reads the features in view (with a margin) and the mosques near its centre.
  void _load() {
    if (!mounted || _size.isEmpty) return;
    final services = context.services;
    final language = context.languageCode;
    final s = _scale;
    final halfW = _size.width / 2 / s * 1.3;
    final halfH = _size.height / 2 / s * 1.3;
    final features = services.map.features(
      south: _lat(_cy + halfH),
      west: _lon(_cx - halfW),
      north: _lat(_cy - halfH),
      east: _lon(_cx + halfW),
      zoom: _zoom,
    );
    final roads = <_Road>[];
    final coast = <Path>[];
    final labels = <_Label>[];
    for (final f in features) {
      switch (f.layer) {
        case MapLayer.place:
          final name = f.displayName(language);
          final p = f.points.firstOrNull;
          if (name != null && p != null) {
            labels.add(_Label(f.kind, _mx(p.$2), _my(p.$1), name));
          }
        case MapLayer.road || MapLayer.coast:
          final path = Path();
          var first = true;
          for (final (lat, lon) in f.points) {
            final x = _mx(lon);
            final y = _my(lat);
            if (first) {
              path.moveTo(x, y);
              first = false;
            } else {
              path.lineTo(x, y);
            }
          }
          if (f.layer == MapLayer.coast) {
            coast.add(path);
          } else {
            roads.add(_Road(f.kind, path));
          }
      }
    }
    // Biggest first, so the small ones lose a label collision, not the cities.
    labels.sort((a, b) => a.kind.compareTo(b.kind));
    var mosques = const <(double, double)>[];
    if (_zoom >= 11) {
      // Half the diagonal of the view in kilometres: a world-unit is 40075 km times cos(lat).
      final km =
          math.sqrt(halfW * halfW + halfH * halfH) *
          40075 *
          math.cos(_lat(_cy) * math.pi / 180);
      mosques = [
        for (final m in services.mosques.nearest(
          _lat(_cy),
          _lon(_cx),
          limit: 150,
          maxKm: km.clamp(1.0, 30.0),
        ))
          (_mx(m.longitude), _my(m.latitude)),
      ];
    }
    setState(() {
      _roads = roads;
      _coast = coast;
      _labels = labels;
      _mosques = mosques;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final type = context.type;
    final place = context.services.settings.place;
    return LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        if (size != _size) {
          _size = size;
          if (!_started) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) setState(_start);
            });
          } else {
            _later();
          }
        }
        return Listener(
          onPointerDown: (e) => _pointers[e.pointer] = e.localPosition,
          onPointerMove: (e) {
            final old = _pointers[e.pointer];
            if (old == null) return;
            final before = Map<int, Offset>.of(_pointers);
            _pointers[e.pointer] = e.localPosition;
            setState(() {
              if (_pointers.length == 1) {
                _pan(e.localPosition - old);
              } else if (_pointers.length >= 2) {
                final ids = _pointers.keys.take(2).toList();
                final a0 = before[ids[0]]!, b0 = before[ids[1]]!;
                final a1 = _pointers[ids[0]]!, b1 = _pointers[ids[1]]!;
                final d0 = (a0 - b0).distance, d1 = (a1 - b1).distance;
                final mid0 = (a0 + b0) / 2, mid1 = (a1 + b1) / 2;
                _pan(mid1 - mid0);
                if (d0 > 1) _zoomAt(mid1, _zoom + math.log(d1 / d0) / math.ln2);
              }
            });
          },
          onPointerUp: (e) {
            _pointers.remove(e.pointer);
            if (_pointers.isEmpty) _later();
          },
          onPointerCancel: (e) {
            _pointers.remove(e.pointer);
            if (_pointers.isEmpty) _later();
          },
          onPointerSignal: (e) {
            if (e is! PointerScrollEvent) return;
            GestureBinding.instance.pointerSignalResolver.register(e, (_) {
              setState(
                () => _zoomAt(e.localPosition, _zoom - e.scrollDelta.dy / 240),
              );
              _later();
            });
          },
          onPointerPanZoomStart: (_) => _lastPanZoomScale = 1,
          onPointerPanZoomUpdate: (e) {
            setState(() {
              _pan(e.localPanDelta);
              if (e.scale > 0 && _lastPanZoomScale > 0) {
                _zoomAt(
                  e.localPosition,
                  _zoom + math.log(e.scale / _lastPanZoomScale) / math.ln2,
                );
              }
              _lastPanZoomScale = e.scale;
            });
          },
          onPointerPanZoomEnd: (_) => _later(),
          child: RawGestureDetector(
            // Claim every touch so the page behind does not scroll while the map moves.
            gestures: {
              EagerGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                    EagerGestureRecognizer.new,
                    (_) {},
                  ),
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  painter: _MapPainter(
                    cx: _cx,
                    cy: _cy,
                    scale: _scale,
                    roads: _roads,
                    coast: _coast,
                    labels: _labels,
                    mosques: _mosques,
                    home: place == null
                        ? null
                        : (_mx(place.longitude), _my(place.latitude)),
                    background: c.surface,
                    roadColor: c.muted,
                    minorRoad: c.line,
                    coastColor: c.focus,
                    mosqueColor: c.primary,
                    textColor: c.ink,
                    haloColor: c.surface,
                    textStyle: type.caption,
                    direction: Directionality.of(context),
                  ),
                ),
                PositionedDirectional(
                  start: 10,
                  bottom: 8,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.surface.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      child: Text(
                        l10n.mapAttribution,
                        style: type.caption.copyWith(fontSize: 10),
                      ),
                    ),
                  ),
                ),
                PositionedDirectional(
                  end: 10,
                  top: 10,
                  child: Column(
                    spacing: 8,
                    children: [
                      ui.IconButton(
                        ariaLabel: l10n.mapZoomIn,
                        variant: ui.ButtonVariant.tonal,
                        icon: const Icon(DeenIcons.plus),
                        disabled: _zoom >= _maxZoom,
                        onClick: () {
                          setState(
                            () => _zoomAt(
                              Offset(_size.width / 2, _size.height / 2),
                              _zoom + 1,
                            ),
                          );
                          _load();
                        },
                      ),
                      ui.IconButton(
                        ariaLabel: l10n.mapZoomOut,
                        variant: ui.ButtonVariant.tonal,
                        icon: const Icon(DeenIcons.minus),
                        disabled: _zoom <= _minZoom,
                        onClick: () {
                          setState(
                            () => _zoomAt(
                              Offset(_size.width / 2, _size.height / 2),
                              _zoom - 1,
                            ),
                          );
                          _load();
                        },
                      ),
                      if (place != null)
                        ui.IconButton(
                          ariaLabel: l10n.mapRecenter,
                          variant: ui.ButtonVariant.tonal,
                          icon: const Icon(DeenIcons.location),
                          onClick: _recenter,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter({
    required this.cx,
    required this.cy,
    required this.scale,
    required this.roads,
    required this.coast,
    required this.labels,
    required this.mosques,
    required this.home,
    required this.background,
    required this.roadColor,
    required this.minorRoad,
    required this.coastColor,
    required this.mosqueColor,
    required this.textColor,
    required this.haloColor,
    required this.textStyle,
    required this.direction,
  });

  final double cx;
  final double cy;
  final double scale;
  final List<_Road> roads;
  final List<Path> coast;
  final List<_Label> labels;
  final List<(double, double)> mosques;
  final (double, double)? home;
  final Color background;
  final Color roadColor;
  final Color minorRoad;
  final Color coastColor;
  final Color mosqueColor;
  final Color textColor;
  final Color haloColor;
  final TextStyle textStyle;
  final TextDirection direction;

  Offset _screen(double x, double y, Size size) => Offset(
    (x - cx) * scale + size.width / 2,
    (y - cy) * scale + size.height / 2,
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    canvas.clipRect(Offset.zero & size);

    // Paths are in the unit square: draw them scaled, with widths divided by the scale.
    canvas.save();
    canvas.translate(size.width / 2 - cx * scale, size.height / 2 - cy * scale);
    canvas.scale(scale);
    Paint line(Color color, double px) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = px / scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final coastPaint = line(coastColor, 1.6);
    for (final p in coast) {
      canvas.drawPath(p, coastPaint);
    }
    final widths = [2.4, 2.0, 1.6, 1.1];
    // Small roads first, so the big ones sit on top.
    for (var kind = 3; kind >= 0; kind--) {
      final paint = line(kind <= 1 ? roadColor : minorRoad, widths[kind]);
      for (final r in roads) {
        if (r.kind == kind) canvas.drawPath(r.path, paint);
      }
    }
    canvas.restore();

    final dot = Paint()..color = mosqueColor;
    for (final (x, y) in mosques) {
      final at = _screen(x, y, size);
      if (!(Offset.zero & size).inflate(8).contains(at)) continue;
      canvas.drawCircle(at, 4, Paint()..color = haloColor);
      canvas.drawCircle(at, 3, dot);
    }

    final taken = <Rect>[];
    for (final l in labels) {
      final at = _screen(l.x, l.y, size);
      if (!(Offset.zero & size).inflate(-2).contains(at)) continue;
      final big = l.kind == 0;
      final tp = TextPainter(
        text: TextSpan(
          text: l.text,
          style: textStyle.copyWith(
            color: textColor,
            fontSize: big ? 13 : (l.kind == 1 ? 11.5 : 10.5),
            fontWeight: big ? FontWeight.w600 : FontWeight.w400,
            shadows: [
              for (final d in const [
                Offset(-1, 0),
                Offset(1, 0),
                Offset(0, -1),
                Offset(0, 1),
              ])
                Shadow(color: haloColor, offset: d, blurRadius: 1),
            ],
          ),
        ),
        textDirection: direction,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: 140);
      final rect = Rect.fromLTWH(
        at.dx + 5,
        at.dy - tp.height / 2,
        tp.width,
        tp.height,
      ).inflate(2);
      if (taken.any(rect.overlaps)) continue;
      taken.add(rect);
      canvas.drawCircle(at, big ? 3 : 2, Paint()..color = textColor);
      tp.paint(canvas, rect.topLeft + const Offset(2, 2));
    }

    if (home case (final x, final y)) {
      final at = _screen(x, y, size);
      canvas.drawCircle(
        at,
        9,
        Paint()..color = mosqueColor.withValues(alpha: 0.22),
      );
      canvas.drawCircle(at, 5, Paint()..color = haloColor);
      canvas.drawCircle(at, 3.5, Paint()..color = mosqueColor);
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) => true;
}

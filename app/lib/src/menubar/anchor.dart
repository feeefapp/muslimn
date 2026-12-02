import 'package:flutter/widgets.dart';

/// The outline of the menu bar panel: a rounded rectangle with a small arrow on its top edge that
/// points at the menu bar icon. The panel's whole surface (photo, cards, buttons) is clipped to it,
/// so the arrow is the same surface as the panel, not a separate system chrome in another colour.
///
/// The window is [anchorHeight] taller than the panel proper; that strip is transparent except for
/// the arrow. Keep [anchorHeight] in step with `MenuBarController.swift`.
abstract final class PanelOutline {
  static const double anchorHeight = 10;
  static const double radius = 22;
  static const double arrowWidth = 26;

  /// The path for a window of [size], with the arrow's tip [anchorX] from the left edge (clamped
  /// so the arrow never runs into a corner).
  static Path path(Size size, double? anchorX) {
    final w = size.width;
    final h = size.height;
    const top = anchorHeight;
    const half = arrowWidth / 2;
    final min = radius + half;
    final max = w - radius - half;
    final cx = (anchorX ?? w / 2).clamp(min, max);
    return Path()
      ..moveTo(radius, top)
      ..lineTo(cx - half, top)
      ..lineTo(cx - 2.5, 1.6)
      ..quadraticBezierTo(cx, 0, cx + 2.5, 1.6)
      ..lineTo(cx + half, top)
      ..lineTo(w - radius, top)
      ..arcToPoint(
        Offset(w, top + radius),
        radius: const Radius.circular(radius),
      )
      ..lineTo(w, h - radius)
      ..arcToPoint(Offset(w - radius, h), radius: const Radius.circular(radius))
      ..lineTo(radius, h)
      ..arcToPoint(Offset(0, h - radius), radius: const Radius.circular(radius))
      ..lineTo(0, top + radius)
      ..arcToPoint(Offset(radius, top), radius: const Radius.circular(radius))
      ..close();
  }
}

/// Clips its child to the [PanelOutline] and draws a hairline along it.
class AnchoredSurface extends StatelessWidget {
  const AnchoredSurface({
    required this.anchorX,
    required this.line,
    required this.child,
    super.key,
  });

  final double? anchorX;

  /// The colour of the hairline round the outline.
  final Color line;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _OutlinePainter(anchorX, line),
      child: ClipPath(
        clipper: _OutlineClipper(anchorX),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

class _OutlineClipper extends CustomClipper<Path> {
  const _OutlineClipper(this.anchorX);

  final double? anchorX;

  @override
  Path getClip(Size size) => PanelOutline.path(size, anchorX);

  @override
  bool shouldReclip(_OutlineClipper old) => old.anchorX != anchorX;
}

class _OutlinePainter extends CustomPainter {
  const _OutlinePainter(this.anchorX, this.line);

  final double? anchorX;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      PanelOutline.path(size, anchorX),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = line,
    );
  }

  @override
  bool shouldRepaint(_OutlinePainter old) =>
      old.anchorX != anchorX || old.line != line;
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_rotation_sensor/flutter_rotation_sensor.dart';

/// The direction the top of the phone points, in degrees clockwise from **magnetic** north, or
/// null where there is no rotation sensor (desktop, web).
///
/// Magnetic on both phones, with no location permission: Android's rotation vector and iOS's
/// `xMagneticNorthZVertical` frame. The qibla screen turns the true bearing into a magnetic one
/// with the place's declination, so the app never needs the person's position.
///
/// The sensor only runs while something listens.
Stream<double>? deviceHeadings() {
  if (kIsWeb || !RotationSensor.isPlatformSupported) return null;
  RotationSensor.referenceFrame = ReferenceFrame.magneticNorth;
  // The default is 5 readings a second, which is what made the dial step. 50 a second feeds the
  // per-frame smoothing in the qibla screen.
  RotationSensor.samplingPeriod = SensorInterval.gameInterval;
  return smoothHeadings(
    RotationSensor.orientationStream.map((e) {
      final q = e.quaternion;
      return headingFromQuaternion(q.w, q.x, q.y, q.z);
    }),
    smoothing: 0.6,
    minStep: 0.1,
  );
}

/// Compass heading in degrees clockwise from magnetic north for a device orientation quaternion
/// (device to world, world x = east, y = north, z = up).
///
/// Euler azimuth breaks down when the phone is held upright, which is how people hold it to find
/// the qibla: the heading then jumps. Instead this takes the direction the top of the phone points
/// when it lies flat-ish, and the direction the back of the phone faces when it stands up; both
/// agree at 45 degrees of tilt, so the switch is seamless.
double headingFromQuaternion(double w, double x, double y, double z) {
  // Top of the phone (device +y) in world coordinates.
  final topEast = 2 * (x * y - z * w);
  final topNorth = 1 - 2 * (x * x + z * z);
  final topUp = 2 * (y * z + x * w);
  double east = topEast;
  double north = topNorth;
  if (topUp.abs() > math.sqrt1_2) {
    // Back of the phone (device -z) in world coordinates.
    east = -2 * (x * z + y * w);
    north = -2 * (y * z - x * w);
  }
  return (math.atan2(east, north) * 180 / math.pi + 360) % 360;
}

/// Steadies a raw compass stream: each reading moves a [smoothing] share of the way along the
/// short arc to the new one (so 359 followed by 1 passes through north, not through south), and
/// a value is passed on only once it has moved [minStep] degrees from the last one passed on.
/// Readings that are not finite are dropped.
///
/// Every listener gets its own run, starting fresh with its first reading.
Stream<double> smoothHeadings(
  Stream<double> source, {
  double smoothing = 0.25,
  double minStep = 0.5,
}) {
  assert(smoothing > 0 && smoothing <= 1);
  return Stream<double>.multi((out) {
    double? current;
    double? sent;
    final subscription = source.listen(
      (raw) {
        if (!raw.isFinite) return;
        final target = _wrap(raw);
        current = current == null
            ? target
            : _wrap(current! + _shortArc(current!, target) * smoothing);
        final last = sent;
        if (last == null || _shortArc(last, current!).abs() >= minStep) {
          sent = current;
          out.add(current!);
        }
      },
      // A hiccup in the sensor is not worth a broken screen; the dial just stays where it was.
      onError: (Object _) {},
      onDone: out.close,
    );
    out.onCancel = subscription.cancel;
  }, isBroadcast: true);
}

double _wrap(double degrees) => (degrees % 360 + 360) % 360;

/// The signed shortest way from [from] to [to], in -180..180.
double _shortArc(double from, double to) => ((to - from + 540) % 360) - 180;

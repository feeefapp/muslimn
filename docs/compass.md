# Live compass

The qibla screen has a static dial (north up, "face south-east") and a live one that turns with the phone and
turns green within 3 degrees of the qibla. The live one needs a heading stream.

## The contract

`Services.headings` is a stream of **magnetic** headings: degrees clockwise from magnetic north to the top of
the phone. The screen compares it with `Qibla.magneticBearing` (the true bearing minus the place's
declination, from the core's WMM2025 model), so the app never needs the person's location. No stream means the
static dial.

## The source

`app/lib/src/sensors/heading.dart`:

- `deviceHeadings()` reads `flutter_rotation_sensor` with `ReferenceFrame.magneticNorth`: Android's rotation
  vector and iOS's `xMagneticNorthZVertical`. Both are fused and calibrated by the OS, and need no permission.
  Returns null on desktop and web.
- `smoothHeadings()` steadies it: each reading moves a quarter of the way along the short arc (359 then 1 passes
  through north), and a value is passed on only after it moved half a degree. Sensor errors are swallowed. Every
  listener runs its own copy, and the sensor stops with the last listener.

## Why not `flutter_compass`

It was tried first and rejected after reading its source: on iOS it reports `trueHeading`, which is only valid
with location permission (otherwise -1, which would read as 359 degrees), and on Android it reports magnetic.
Two meanings behind one number, and Muslimn does not ask for location. Check this again before swapping packages.

## Not verified on a device

Smoothing and the screen are tested with fake streams (`app/test/heading_test.dart`). The real sensor has not
been seen on a phone: no iOS or Android project exists yet. No calibration hint is shown yet; both OSes report an
accuracy that could drive a "move the phone in a figure of eight" notice.

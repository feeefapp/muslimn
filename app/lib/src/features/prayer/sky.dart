import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../data/models.dart';
import '../../data/prayer_service.dart';
import '../../ui/theme.dart';

/// The sky Today shows, by where the day stands between the prayers.
enum SkyPhase {
  /// Fajr to sunrise.
  dawn,

  /// Sunrise to Asr.
  day,

  /// Asr to Maghrib: the golden hour.
  golden,

  /// Maghrib to Isha.
  dusk,

  /// Isha to the next Fajr.
  night;

  /// The phase at [now] from today's times.
  static SkyPhase at(PrayerSchedule schedule, DateTime now) {
    final t = schedule.today;
    if (now.isBefore(t[Prayer.fajr])) return night;
    if (now.isBefore(t[Prayer.sunrise])) return dawn;
    if (now.isBefore(t[Prayer.asr])) return day;
    if (now.isBefore(t[Prayer.maghrib])) return golden;
    if (now.isBefore(t[Prayer.isha])) return dusk;
    return night;
  }

  String get asset => 'assets/backgrounds/$name.webp';
}

/// A photograph for the top of Today, bundled with the app (nothing is fetched), shown from the top
/// and faded into the page toward the bottom, with a light scrim at the very top so the bar and the
/// status icons stay readable. Credits: `docs/data-licenses.md` and About.
class SkyBackdrop extends StatelessWidget {
  const SkyBackdrop({required this.phase, this.height, super.key});

  final SkyPhase phase;

  /// The photo's height; by default it follows the width (a phone's top third and more).
  final double? height;

  /// How the top of the photo reads: light icons in the status bar, since every photo is dark or
  /// saturated there.
  static const overlay = SystemUiOverlayStyle(
    statusBarColor: Color(0x00000000),
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
  );

  @override
  Widget build(BuildContext context) {
    final page = context.colors.surface;
    final width = MediaQuery.sizeOf(context).width;
    final height = this.height ?? (width * 1.2).clamp(380.0, 640.0);
    Color fade(double a) => page.withValues(alpha: a);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 700),
              // The switcher loosens its children's constraints; expand so the photo fills the box.
              child: SizedBox.expand(
                key: ValueKey(phase),
                child: Image.asset(
                  phase.asset,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  cacheWidth: 1080,
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                ),
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x73000000),
                    Color(0x47000000),
                    Color(0x00000000),
                  ],
                  stops: [0, 0.38, 0.64],
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    fade(0),
                    fade(0),
                    fade(0.34),
                    fade(0.7),
                    fade(0.93),
                    fade(1),
                  ],
                  stops: const [0, 0.3, 0.5, 0.68, 0.86, 1],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../data/models.dart';
import '../../data/prayer_service.dart';
import '../../engine/engine.dart';
import '../../ui/format.dart';
import '../../ui/kit.dart';
import '../../ui/now.dart';
import '../../ui/theme.dart';
import '../places/place_picker.dart';
import '../settings/prayer_settings_screen.dart';
import 'day_line.dart';
import 'sky.dart';

/// The home tab: the next prayer and how long until it, the day's times, and the night.
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  /// The icon for each prayer, shared with the macOS menu bar panel.
  static const icons = {
    Prayer.fajr: DeenIcons.moonStars,
    Prayer.sunrise: DeenIcons.sunrise,
    Prayer.dhuhr: DeenIcons.sun,
    Prayer.asr: DeenIcons.sunHorizon,
    Prayer.maghrib: DeenIcons.sunset,
    Prayer.isha: DeenIcons.moon,
  };

  @override
  Widget build(BuildContext context) {
    final services = context.services;
    return ListenableBuilder(
      listenable: services.settings,
      builder: (context, _) {
        final place = services.settings.place;
        if (place == null) {
          return MuslimnPage(
            title: context.l10n.tabToday,
            child: const _NoPlace(),
          );
        }
        return NowBuilder(
          builder: (context, now) => _Today(place: place, now: now),
        );
      },
    );
  }
}

/// A time of day in the list's trailing slot: bigger and steadier than the kit's muted value.
TextStyle _timeStyle(
  BuildContext context, {
  Color? color,
  FontWeight weight = FontWeight.w300,
}) {
  final type = context.type;
  return type.title.copyWith(
    fontSize: type.lang.isArabic ? 20 : 18,
    color: color,
    fontWeight: weight,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

class _NoPlace extends StatelessWidget {
  const _NoPlace();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: ui.Button(
        variant: ui.ButtonVariant.filled,
        controlSize: ui.ControlSize.large,
        onClick: () => context.push(const PlacePickerScreen()),
        children: [
          const Icon(DeenIcons.location),
          Text(context.l10n.changePlace),
        ],
      ),
    );
  }
}

class _Today extends StatelessWidget {
  const _Today({required this.place, required this.now});

  final Place place;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final services = context.services;
    final settings = services.settings;
    final l10n = context.l10n;

    PrayerSchedule? schedule;
    try {
      schedule = services.prayer.schedule(
        place: place,
        now: now,
        method: settings.method,
        hanafiAsr: settings.hanafiAsr,
      );
    } on EngineException {
      // Polar day or night: no times to draw; the page says so.
    }

    return MuslimnPage(
      title: context.placeName(place),
      backTitle: l10n.tabToday,
      // The city sits in the bar's glass; the dates and the next prayer sit on the photo below.
      titleDisplay: ui.TitleDisplay.inline,
      background: schedule == null
          ? null
          : SkyBackdrop(phase: SkyPhase.at(schedule, now)),
      trailing: ui.ToolbarGroup(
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 24,
        children: [
          if (schedule != null) ...[
            DateLines(
              gregorian: context.longDate(schedule.today[Prayer.fajr]),
              hijri: context.hijriDate(
                services.prayer.hijriOn(
                  place,
                  now,
                  adjust: settings.hijriAdjust,
                ),
              ),
            ),
            // Room for the photo to show before the card.
            const SizedBox(height: 72),
            NextPrayerCard(schedule: schedule, now: now),
            PrayerTimesList(schedule: schedule, now: now),
            _Night(schedule: schedule),
            const _MethodFooter(),
          ] else
            const _Unavailable(),
        ],
      ),
    );
  }
}

/// The two dates, white on the photo. Today and the macOS menu bar panel share it.
class DateLines extends StatelessWidget {
  const DateLines({required this.gregorian, required this.hijri, super.key});

  final String gregorian;
  final String hijri;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    const shadow = [Shadow(color: Color(0x8C000000), blurRadius: 12)];
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(
            gregorian,
            style: type.title.copyWith(
              color: const Color(0xFFFFFFFF),
              fontWeight: FontWeight.w300,
              shadows: shadow,
            ),
          ),
          Text(
            hijri,
            style: type.body.copyWith(
              color: const Color(0xE6FFFFFF),
              shadows: shadow,
            ),
          ),
        ],
      ),
    );
  }
}

/// The next prayer, big, with the countdown and the day's line, on one piece of kit glass with a
/// wash of Feeef green.
class NextPrayerCard extends StatelessWidget {
  const NextPrayerCard({required this.schedule, required this.now, super.key});

  final PrayerSchedule schedule;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = context.type;
    final l10n = context.l10n;
    final use24h = context.services.settings.use24h;
    final next = schedule.next(now);
    final remaining = next.at.difference(now);
    final radius = ui.ThemeProvider.of(context).sizes.radiusGlass;

    return ui.GlassGroup(
      label: l10n.nextPrayer,
      radius: radius,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          // Inside the glass's 1px border, so the wash follows the glass edge.
          shape: ui.SuperellipseBorder(radius: radius - 1),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              c.primary.withValues(alpha: c.isDark ? 0.24 : 0.34),
              c.primary.withValues(alpha: 0.04),
            ],
          ),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                spacing: 8,
                children: [
                  Icon(
                    TodayScreen.icons[next.prayer],
                    size: Metrics.icon,
                    color: c.focus,
                  ),
                  Expanded(
                    child: Text(
                      l10n.nextPrayer,
                      style: type.label.copyWith(color: c.focus),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      context.prayerName(next.prayer),
                      style: type.display.copyWith(
                        fontSize: type.lang.isArabic ? 44 : 40,
                      ),
                    ),
                  ),
                  Text(
                    context.clock(next.at, use24h: use24h),
                    style: type.display.copyWith(
                      fontSize: type.lang.isArabic ? 36 : 34,
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                ],
              ),
              Text(
                next.tomorrow
                    ? l10n.tomorrowAt(context.clock(next.at, use24h: use24h))
                    : l10n.inDuration(context.duration(remaining)),
                style: type.bodySmall.copyWith(
                  color: c.ink.withValues(alpha: 0.75),
                ),
              ),
              const SizedBox(height: 14),
              DayLine(day: schedule.today, now: now),
            ],
          ),
        ),
      ),
    );
  }
}

class PrayerTimesList extends StatelessWidget {
  const PrayerTimesList({required this.schedule, required this.now, super.key});

  final PrayerSchedule schedule;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final use24h = context.services.settings.use24h;
    final current = schedule.current(now);
    final next = schedule.next(now);

    return ui.ListSection(
      children: [
        for (final p in Prayer.values)
          _timeRow(
            context,
            prayer: p,
            time: context.clock(schedule.today[p], use24h: use24h),
            isCurrent: p == current,
            isNext: !next.tomorrow && p == next.prayer,
            passed: schedule.today[p].isBefore(now),
          ),
      ],
    );
  }

  /// A row, not a widget: the list reads its rows' `leading` and `selected` to place hairlines.
  static ui.ListRow _timeRow(
    BuildContext context, {
    required Prayer prayer,
    required String time,
    required bool isCurrent,
    required bool isNext,
    required bool passed,
  }) {
    final c = context.colors;
    // Sunrise is a boundary, not a prayer: drawn quieter.
    final marker = prayer == Prayer.sunrise;
    final dim = passed && !isCurrent;
    final color = marker || dim ? c.muted : c.ink;
    final highlighted = isNext || isCurrent;
    final weight = highlighted ? FontWeight.w500 : FontWeight.w300;
    return ui.ListRow(
      key: ValueKey(prayer),
      selected: isNext,
      leading: DecoratedBox(
        decoration: ShapeDecoration(
          shape: const CircleBorder(),
          color: highlighted
              ? c.primary.withValues(alpha: 0.45)
              : c.ink.withValues(alpha: 0.06),
        ),
        child: SizedBox.square(
          dimension: 32,
          child: Icon(TodayScreen.icons[prayer], size: 18, color: color),
        ),
      ),
      title: Text(
        context.prayerName(prayer),
        style: TextStyle(color: color, fontWeight: weight),
      ),
      subtitle: isCurrent && !isNext ? Text(context.l10n.nowPrayer) : null,
      trailing: Text(
        time,
        style: _timeStyle(context, color: color, weight: weight),
      ),
    );
  }
}

class _Night extends StatelessWidget {
  const _Night({required this.schedule});

  final PrayerSchedule schedule;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final use24h = context.services.settings.use24h;
    final ink = context.colors.ink;
    return ui.ListSection(
      children: [
        ui.ListRow(
          leading: const Icon(DeenIcons.moon),
          title: Text(l10n.nightMiddle),
          trailing: Text(
            context.clock(schedule.middleOfNight, use24h: use24h),
            style: _timeStyle(context, color: ink),
          ),
        ),
        ui.ListRow(
          leading: const Icon(DeenIcons.moonStars),
          title: Text(l10n.nightLastThird),
          trailing: Text(
            context.clock(schedule.lastThirdOfNight, use24h: use24h),
            style: _timeStyle(context, color: ink),
          ),
        ),
      ],
    );
  }
}

class _MethodFooter extends StatelessWidget {
  const _MethodFooter();

  @override
  Widget build(BuildContext context) {
    final services = context.services;
    final settings = services.settings;
    final l10n = context.l10n;
    final info = services.prayer.methods().firstWhere(
      (m) => m.id == settings.method,
    );
    final isha = info.ishaAngle != null
        ? context.degrees(info.ishaAngle!)
        : context.muslimn.digits(
            l10n.ishaAfterMaghrib(info.ishaMinutesAfterMaghrib ?? 0),
          );
    final angles = l10n.methodAngles(context.degrees(info.fajrAngle), isha);
    return ui.ListSection(
      label: l10n.methodTitle,
      children: [
        ui.ListRow(
          leading: const Icon(DeenIcons.sliders),
          title: Text(context.methodName(settings.method)),
          subtitle: Text(angles),
          chevron: true,
          onClick: () => context.push(const PrayerSettingsScreen()),
        ),
      ],
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        ui.Notice(
          tone: ui.NoticeTone.warning,
          icon: const Icon(DeenIcons.warning, size: 16),
          title: Text(l10n.polarTitle),
          child: Text(l10n.polarBody, style: context.type.bodySmall),
        ),
        ui.Button(
          variant: ui.ButtonVariant.tonal,
          onClick: () => context.push(const PlacePickerScreen()),
          children: [const Icon(DeenIcons.location), Text(l10n.changePlace)],
        ),
      ],
    );
  }
}

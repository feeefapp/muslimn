import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';

import '../app/services.dart';
import '../data/models.dart';
import '../data/prayer_service.dart';
import '../engine/engine.dart';
import '../features/prayer/sky.dart';
import '../features/prayer/today_screen.dart';
import '../ui/backdrop.dart';
import '../ui/emblem.dart';
import '../ui/format.dart';
import '../ui/kit.dart';
import '../ui/now.dart';
import '../ui/theme.dart';
import 'anchor.dart';

/// The macOS menu bar popover: the sky photo, the date, the next prayer and the day's times, with
/// the same pieces as the Today tab, plus "Open" and "Quit".
class MenuBarPanel extends StatelessWidget {
  const MenuBarPanel({
    required this.onOpenApp,
    required this.onQuit,
    this.anchorX,
    super.key,
  });

  /// The panel's size in logical pixels, without the arrow strip above it ([PanelOutline]). The
  /// native side opens the window at this size plus the strip (and a little shorter on a small
  /// screen: the panel scrolls).
  static const Size size = Size(384, 640);

  /// The window's size: the panel and the strip for the arrow.
  static Size get windowSize =>
      Size(size.width, size.height + PanelOutline.anchorHeight);

  final VoidCallback onOpenApp;
  final VoidCallback onQuit;

  /// Where the arrow's tip is, from the window's left edge; null centres it.
  final double? anchorX;

  @override
  Widget build(BuildContext context) {
    final services = context.services;
    return ListenableBuilder(
      listenable: services.settings,
      builder: (context, _) {
        final place = services.settings.place;
        if (place == null) {
          return _Frame(
            anchorX: anchorX,
            background: const MuslimnGlow(height: 320),
            onOpenApp: onOpenApp,
            onQuit: onQuit,
            children: [
              const SizedBox(height: 56),
              const Center(child: MuslimnEmblem(size: 120)),
              const SizedBox(height: 8),
              _Message(context.l10n.menuBarNoPlace),
            ],
          );
        }
        return NowBuilder(
          builder: (context, now) => _Body(
            anchorX: anchorX,
            place: place,
            now: now,
            onOpenApp: onOpenApp,
            onQuit: onQuit,
          ),
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.anchorX,
    required this.place,
    required this.now,
    required this.onOpenApp,
    required this.onQuit,
  });

  final double? anchorX;
  final Place place;
  final DateTime now;
  final VoidCallback onOpenApp;
  final VoidCallback onQuit;

  @override
  Widget build(BuildContext context) {
    final services = context.services;
    final settings = services.settings;
    PrayerSchedule? schedule;
    try {
      schedule = services.prayer.schedule(
        place: place,
        now: now,
        method: settings.method,
        hanafiAsr: settings.hanafiAsr,
      );
    } on EngineException {
      // Polar day or night: no times; the panel says so.
    }
    if (schedule == null) {
      return _Frame(
        anchorX: anchorX,
        background: const MuslimnGlow(height: 320),
        onOpenApp: onOpenApp,
        onQuit: onQuit,
        children: [
          const SizedBox(height: 96),
          _Message(context.l10n.polarBody),
        ],
      );
    }
    return _Frame(
      anchorX: anchorX,
      background: SkyBackdrop(
        phase: SkyPhase.at(schedule, now),
        height: 320 + PanelOutline.anchorHeight,
      ),
      onOpenApp: onOpenApp,
      onQuit: onQuit,
      children: [
        _Header(
          place: context.placeName(place),
          gregorian: context.longDate(schedule.today[Prayer.fajr]),
          hijri: context.hijriDate(
            services.prayer.hijriOn(place, now, adjust: settings.hijriAdjust),
          ),
        ),
        // Room for the photo to show before the card.
        const SizedBox(height: 12),
        NextPrayerCard(schedule: schedule, now: now),
        _CompactTimes(schedule: schedule, now: now),
      ],
    );
  }
}

/// The scrolling column over the photo, with the two actions pinned under it.
class _Frame extends StatelessWidget {
  const _Frame({
    required this.anchorX,
    required this.background,
    required this.children,
    required this.onOpenApp,
    required this.onQuit,
  });

  final double? anchorX;
  final Widget background;
  final List<Widget> children;
  final VoidCallback onOpenApp;
  final VoidCallback onQuit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnchoredSurface(
      anchorX: anchorX,
      line: c.ink.withValues(alpha: c.isDark ? 0.16 : 0.12),
      child: ColoredBox(
        color: c.surface,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // The photo starts at the very top, behind the arrow, so the arrow is the photo's
            // own edge.
            Align(alignment: Alignment.topCenter, child: background),
            Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      16,
                      PanelOutline.anchorHeight + 14,
                      16,
                      12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 12,
                      children: children,
                    ),
                  ),
                ),
                _Actions(onOpenApp: onOpenApp, onQuit: onQuit),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The day's six times in rows tighter than the Today tab's: the panel is a glance, not a page.
class _CompactTimes extends StatelessWidget {
  const _CompactTimes({required this.schedule, required this.now});

  final PrayerSchedule schedule;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = context.type;
    final use24h = context.services.settings.use24h;
    final current = schedule.current(now);
    final next = schedule.next(now);
    final radius = ui.ThemeProvider.of(context).sizes.radiusGlass;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: ui.SuperellipseBorder(radius: radius),
        color: c.soft,
      ),
      child: Column(
        children: [
          for (final p in Prayer.values)
            _CompactRow(
              prayer: p,
              time: context.clock(schedule.today[p], use24h: use24h),
              isNext: !next.tomorrow && p == next.prayer,
              isCurrent: p == current,
              passed: schedule.today[p].isBefore(now),
              last: p == Prayer.values.last,
              type: type,
            ),
        ],
      ),
    );
  }
}

class _CompactRow extends StatelessWidget {
  const _CompactRow({
    required this.prayer,
    required this.time,
    required this.isNext,
    required this.isCurrent,
    required this.passed,
    required this.last,
    required this.type,
  });

  final Prayer prayer;
  final String time;
  final bool isNext;
  final bool isCurrent;
  final bool passed;
  final bool last;
  final MuslimnType type;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final marker = prayer == Prayer.sunrise;
    final highlighted = isNext || isCurrent;
    final color = marker || (passed && !isCurrent) ? c.muted : c.ink;
    final weight = highlighted ? FontWeight.w500 : FontWeight.w300;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isNext
            ? c.primary.withValues(alpha: c.isDark ? 0.22 : 0.14)
            : null,
        border: last
            ? null
            : BorderDirectional(bottom: BorderSide(color: c.line)),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 7, 16, 7),
        child: Row(
          spacing: 12,
          children: [
            DecoratedBox(
              decoration: ShapeDecoration(
                shape: const CircleBorder(),
                color: highlighted
                    ? c.primary.withValues(alpha: 0.45)
                    : c.ink.withValues(alpha: 0.06),
              ),
              child: SizedBox.square(
                dimension: 28,
                child: Icon(TodayScreen.icons[prayer], size: 16, color: color),
              ),
            ),
            Expanded(
              child: Text(
                context.prayerName(prayer),
                style: type.body.copyWith(color: color, fontWeight: weight),
              ),
            ),
            if (isCurrent && !isNext)
              Text(
                context.l10n.nowPrayer,
                style: type.bodySmall.copyWith(color: c.muted),
              ),
            Text(
              time,
              style: type.title.copyWith(
                fontSize: type.lang.isArabic ? 19 : 17,
                color: color,
                fontWeight: weight,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.place,
    required this.gregorian,
    required this.hijri,
  });

  final String place;
  final String gregorian;
  final String hijri;

  @override
  Widget build(BuildContext context) {
    const shadow = [Shadow(color: Color(0x8C000000), blurRadius: 12)];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Expanded(
          child: DateLines(gregorian: gregorian, hijri: hijri),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            spacing: 4,
            children: [
              const Icon(
                DeenIcons.location,
                size: 16,
                color: Color(0xFFFFFFFF),
                shadows: shadow,
              ),
              Text(
                place,
                style: context.type.label.copyWith(
                  color: const Color(0xFFFFFFFF),
                  shadows: shadow,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: context.type.body.copyWith(color: context.colors.muted),
    ),
  );
}

class _Actions extends StatelessWidget {
  const _Actions({required this.onOpenApp, required this.onQuit});

  final VoidCallback onOpenApp;
  final VoidCallback onQuit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            child: ui.Button(
              variant: ui.ButtonVariant.filled,
              onClick: onOpenApp,
              children: [const Icon(DeenIcons.mosque), Text(l10n.obOpenApp)],
            ),
          ),
          ui.Button(
            variant: ui.ButtonVariant.tonal,
            onClick: onQuit,
            children: [Text(l10n.menuBarQuit)],
          ),
        ],
      ),
    );
  }
}

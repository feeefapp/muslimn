# Prayer reminders

Off by default. Turning them on is the moment the system asks for notification permission; refusing leaves
them off and says so. Everything is local: no server, no account, no push token.

## How it works

A phone does not let an app run on a schedule, so Muslimn does not try. It hands the operating system a rolling
window of **local notifications** and tops the window up whenever the app opens.

| Piece | Where | What |
|---|---|---|
| `ReminderPlanner` | `app/lib/src/notify/reminder.dart` | Pure. Asks the core for each day's times at the chosen place and returns the reminders for the enabled prayers, in time order, none in the past. |
| `ReminderCoordinator` | `app/lib/src/notify/coordinator.dart` | Re-plans on launch, when the app resumes, and when the place, method, Asr rule, lead, prayers or language change. An unrelated setting does nothing. |
| `ReminderScheduler` | `app/lib/src/notify/scheduler.dart` | The platform edge: ask permission, replace everything pending, cancel everything. The real one wraps `flutter_local_notifications`; tests use a recording fake. |

The text is the app language (not the device's), with the person's digit style.

## The window

iOS keeps at most 64 pending local notifications, so the window is `clamp(60 / enabled prayers, 1, 14)` days:
five prayers is 12 days, six is 10, one is 14. Open the app at least that often and reminders never lapse. A
change of lead or prayers rebuilds the window at once.

## Choices and limits

- **Default notification sound only.** No adhan audio: recordings need a license and a decision (see
  [data-licenses.md](data-licenses.md)). Per-prayer sounds come with the audio work.
- **Lead time** is 0, 5, 10, 15 or 30 minutes before. A prayer already inside its lead is skipped, not fired
  late.
- **Daylight-saving changes** are handled because each reminder is computed from the place's own time zone,
  not from a fixed offset.
- **Verified on Android, not yet on iOS.** The planner and coordinator are tested against the real core and a
  fake platform (`app/test/reminders_test.dart`, `reminders_screen_test.dart`). On an Android 14 emulator the
  permission prompt appears when reminders are turned on, the alarms register with the system
  (`adb shell dumpsys alarm`), and Asr and Maghrib notifications fired on the minute with the app closed
  (clock moved with `adb shell cmd alarm set-time`; screenshots `20-android-*`). iOS has not been seen: its
  runner exists, but this machine has no iOS platform installed to build it.

## Android: exact alarms

Android only delivers a notification on the minute if the person has allowed **Alarms & reminders** for the
app (`SCHEDULE_EXACT_ALARM`; Android 14 denies it by default for new installs). Without it the system may hold
an alarm for up to an hour (`window=+1h` in `dumpsys alarm`), which is useless for a prayer reminder.

So the app does not pretend: it schedules inexactly when it cannot do better, and Reminders shows a notice,
**Exact timing is off**, with a button to the system page. It never opens that page by itself. When the person
comes back the screen re-checks, the coordinator re-plans on resume, and the alarms switch to exact
(`exactAllowReason=permission`, `window=0`) with the notice gone. `ReminderScheduler.canScheduleExactly()` and
`openExactAlarmSettings()` are the two calls; the fake in the tests answers both.

The manifest declares the notification, boot-completed and exact-alarm entries and the plugin's receivers
(`app/android/app/src/main/AndroidManifest.xml`). The status-bar glyph is `ic_stat_muslimn`, drawn by
`design/app-icon/make_app_icon.py`; `res/raw/keep.xml` stops release builds from shrinking it away.

iOS needs no entitlement for local notifications; `AppDelegate.swift` sets the notification-center
  delegate so reminders also show while the app is open.

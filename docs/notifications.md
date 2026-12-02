# Prayer reminders

Off by default. Turning them on is the moment the system asks for notification permission; refusing leaves
them off and says so. Everything is local: no server, no account, no push token.

## How it works

A phone does not let an app run on a schedule, so Deen does not try. It hands the operating system a rolling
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
- **Not verified on a device.** The coordinator and planner run against the real core and a fake platform
  (`app/test/reminders_test.dart`); the plugin compiles for macOS. The permission prompt and the actual firing
  have not been seen on iOS or Android, because only a macOS project exists so far.
- **Android** will need the manifest entries for exact alarms and boot completion, and the iOS project the
  notification entitlement, when those runners are added.

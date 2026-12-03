import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'reminder.dart';

/// What the reminders need from the platform: ask permission, replace the pending notifications,
/// remove them all. The real one wraps the OS notification centre; tests use a recording fake.
abstract interface class ReminderScheduler {
  /// Whether notifications can be shown now, asking the person if they have not decided yet.
  Future<bool> requestPermission();

  /// Cancels every pending reminder and schedules [reminders] with [text] for each.
  Future<void> replaceAll(
    List<Reminder> reminders,
    ReminderText Function(Reminder) text,
  );

  Future<void> cancelAll();

  /// Whether a reminder can arrive at its exact minute. True everywhere except Android 12 and
  /// later, where the person allows "Alarms & reminders" for the app in Settings; without it Android
  /// may hold a reminder for up to an hour.
  Future<bool> canScheduleExactly();

  /// Opens the system page where the person allows exact alarms. Does nothing off Android.
  Future<void> openExactAlarmSettings();
}

/// A scheduler that does nothing. For a second Flutter engine in the same process (the macOS menu
/// bar panel) that must never touch the reminders the main engine plans.
class IdleScheduler implements ReminderScheduler {
  const IdleScheduler();

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> replaceAll(
    List<Reminder> reminders,
    ReminderText Function(Reminder) text,
  ) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<bool> canScheduleExactly() async => true;

  @override
  Future<void> openExactAlarmSettings() async {}
}

/// The words of one notification, already localized.
class ReminderText {
  const ReminderText({required this.title, required this.body});

  final String title;
  final String body;
}

/// Reminders through `flutter_local_notifications`. Works offline; nothing leaves the device.
class LocalNotificationScheduler implements ReminderScheduler {
  LocalNotificationScheduler([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _ready;

  static const _channel = AndroidNotificationDetails(
    'prayer_reminders',
    'Prayer reminders',
    channelDescription:
        'A notification at or before each prayer time you choose.',
    importance: Importance.high,
    priority: Priority.high,
  );

  Future<void> _init() => _ready ??= _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@drawable/ic_stat_muslimn'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      macOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ),
  );

  @override
  Future<bool> requestPermission() async {
    await _init();
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    final mac = _plugin
        .resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin
        >();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      return await ios.requestPermissions(alert: true, sound: true) ?? false;
    }
    if (mac != null) {
      return await mac.requestPermissions(alert: true, sound: true) ?? false;
    }
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    return false;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<bool> canScheduleExactly() async {
    final android = _android;
    if (android == null) return true;
    return await android.canScheduleExactNotifications() ?? false;
  }

  @override
  Future<void> openExactAlarmSettings() async {
    await _android?.requestExactAlarmsPermission();
  }

  @override
  Future<void> replaceAll(
    List<Reminder> reminders,
    ReminderText Function(Reminder) text,
  ) async {
    await _init();
    await _plugin.cancelAll();
    // Without the exact-alarm permission a reminder still arrives, but Android may hold it for up
    // to an hour; the Reminders screen tells the person how to allow it.
    final exact = await canScheduleExactly();
    for (final r in reminders) {
      final words = text(r);
      await _plugin.zonedSchedule(
        id: r.id,
        title: words.title,
        body: words.body,
        scheduledDate: r.at,
        notificationDetails: const NotificationDetails(
          android: _channel,
          iOS: DarwinNotificationDetails(),
          macOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  @override
  Future<void> cancelAll() async {
    await _init();
    await _plugin.cancelAll();
  }
}

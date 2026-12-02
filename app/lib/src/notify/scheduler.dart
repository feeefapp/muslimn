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
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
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
      final ok = await android.requestNotificationsPermission() ?? false;
      await android.requestExactAlarmsPermission();
      return ok;
    }
    return false;
  }

  @override
  Future<void> replaceAll(
    List<Reminder> reminders,
    ReminderText Function(Reminder) text,
  ) async {
    await _init();
    await _plugin.cancelAll();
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
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    }
  }

  @override
  Future<void> cancelAll() async {
    await _init();
    await _plugin.cancelAll();
  }
}

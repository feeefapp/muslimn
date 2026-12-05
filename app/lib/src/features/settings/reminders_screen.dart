import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../notify/reminder.dart';
import '../../ui/format.dart';
import '../../ui/theme.dart';
import '../../ui/kit.dart';

/// Prayer reminders: the master switch, which prayers, and how long before.
class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen>
    with WidgetsBindingObserver {
  bool _denied = false;

  /// False when the platform may delay reminders (Android without exact alarms).
  bool _exact = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkExact();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from the system's settings page: the person may have allowed it.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkExact();
  }

  Future<void> _checkExact() async {
    final exact = await context.services.reminders.canScheduleExactly();
    if (mounted) setState(() => _exact = exact);
  }

  Future<void> _toggle(bool on) async {
    final reminders = context.services.reminders;
    if (!on) {
      setState(() => _denied = false);
      await reminders.disable();
      return;
    }
    final granted = await reminders.enable();
    if (mounted) setState(() => _denied = !granted);
    await _checkExact();
  }

  @override
  Widget build(BuildContext context) {
    final services = context.services;
    final settings = services.settings;
    final l10n = context.l10n;
    final muslimn = context.muslimn;

    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final on = settings.remindersOn;
        return MuslimnPage(
          title: l10n.remindersTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 24,
            children: [
              ui.ListSection(
                footer: Text(l10n.remindersHint),
                children: [
                  ui.ListRow(
                    leading: const Icon(DeenIcons.bell),
                    title: Text(l10n.remindersSwitch),
                    trailing: ui.SlideSwitch(
                      label: l10n.remindersSwitch,
                      checked: on,
                      onCheckedChange: _toggle,
                    ),
                  ),
                ],
              ),
              if (_denied)
                ui.Notice(
                  icon: const Icon(DeenIcons.bellSlash, size: 16),
                  title: Text(l10n.remindersSwitch),
                  child: Text(
                    l10n.remindersDenied,
                    style: context.type.bodySmall,
                  ),
                ),
              if (on && !_exact)
                ui.Notice(
                  tone: ui.NoticeTone.warning,
                  icon: const Icon(DeenIcons.warning, size: 16),
                  title: Text(l10n.remindersExactTitle),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 12,
                    children: [
                      Text(
                        l10n.remindersExactBody,
                        style: context.type.bodySmall,
                      ),
                      ui.Button(
                        variant: ui.ButtonVariant.tonal,
                        onClick: services.reminders.openExactAlarmSettings,
                        children: [Text(l10n.remindersExactButton)],
                      ),
                    ],
                  ),
                ),
              if (on) ...[
                ui.ListSection(
                  header: Text(l10n.remindersWhich),
                  children: [
                    for (final p in reminderPrayers)
                      ui.ListRow(
                        title: Text(context.prayerName(p)),
                        trailing: ui.SlideSwitch(
                          label: context.prayerName(p),
                          checked: settings.reminderPrayers.contains(p),
                          onCheckedChange: (v) =>
                              settings.setReminderPrayer(p, on: v),
                        ),
                      ),
                  ],
                ),
                ui.ListSection(
                  header: Text(l10n.adhkarTitle),
                  footer: Text(l10n.adhkarRemindersHint),
                  children: [
                    for (final (kind, label) in [
                      (AdhkarKind.morning, l10n.adhkarMorningTitle),
                      (AdhkarKind.evening, l10n.adhkarEveningTitle),
                    ])
                      ui.ListRow(
                        leading: const Icon(DeenIcons.tasbih),
                        title: Text(label),
                        trailing: ui.SlideSwitch(
                          label: label,
                          checked: settings.reminderAdhkar.contains(kind),
                          onCheckedChange: (v) =>
                              settings.setReminderAdhkar(kind, on: v),
                        ),
                      ),
                  ],
                ),
                ui.ListSection(
                  header: Text(l10n.remindersWhen),
                  children: [
                    for (final minutes in reminderLeads)
                      ui.ListRow(
                        title: Text(
                          minutes == 0
                              ? l10n.reminderAtTime
                              : muslimn.digits(
                                  l10n.reminderMinutesBefore(minutes),
                                ),
                        ),
                        trailing: settings.reminderLead == minutes
                            ? const Icon(DeenIcons.check)
                            : null,
                        onClick: () => settings.setReminderLead(minutes),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

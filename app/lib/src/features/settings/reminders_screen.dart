import 'package:deen_design/deen_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../notify/reminder.dart';
import '../../ui/format.dart';
import '../../ui/theme.dart';

/// Prayer reminders: the master switch, which prayers, and how long before.
class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  bool _denied = false;

  Future<void> _toggle(bool on) async {
    final reminders = context.services.reminders;
    if (!on) {
      setState(() => _denied = false);
      await reminders.disable();
      return;
    }
    final granted = await reminders.enable();
    if (mounted) setState(() => _denied = !granted);
  }

  @override
  Widget build(BuildContext context) {
    final services = context.services;
    final settings = services.settings;
    final l10n = context.l10n;
    final deen = context.deen;

    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final on = settings.remindersOn;
        return ui.NavigationPage(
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
                  header: Text(l10n.remindersWhen),
                  children: [
                    for (final minutes in reminderLeads)
                      ui.ListRow(
                        title: Text(
                          minutes == 0
                              ? l10n.reminderAtTime
                              : deen.digits(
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

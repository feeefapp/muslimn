import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import 'src/app/bootstrap.dart';
import 'src/auth/feeef_config.dart';
import 'src/app/boot.dart';
import 'src/app/services.dart';
import 'src/menubar/host.dart';
import 'src/menubar/menu_bar_app.dart';
import 'src/menubar/sync.dart';
import 'src/sensors/heading.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // The splash is on screen before the first launch's work (opening the core, installing the
  // Quran pack) starts.
  runApp(MuslimnBoot(start: _start));
}

Future<Services> _start() async {
  final support = await getApplicationSupportDirectory();
  await Directory(support.path).create(recursive: true);
  final services = await Bootstrap.run(
    supportDir: support,
    auth: FeeefConfig.auth(),
    headings: deviceHeadings(),
  );
  // macOS: the menu bar item (its own engine) follows what this window saves.
  if (Platform.isMacOS) MenuBarSync(services.settings).start();
  return services;
}

/// macOS: the menu bar item and its panel, in a second engine the native side starts at launch
/// (`MenuBarController.swift`). Nothing else in the app runs here: no pack install, no reminders.
@pragma('vm:entry-point')
Future<void> menuBarMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  final host = MenuBarHost(services: await Bootstrap.runPanel());
  await host.start();
  runApp(MenuBarApp(host: host));
}

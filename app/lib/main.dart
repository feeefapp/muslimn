import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import 'src/app/app.dart';
import 'src/app/bootstrap.dart';
import 'src/sensors/heading.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final support = await getApplicationSupportDirectory();
  await Directory(support.path).create(recursive: true);
  final services = await Bootstrap.run(
    supportDir: support,
    headings: deviceHeadings(),
  );
  runApp(DeenApp(services: services));
}

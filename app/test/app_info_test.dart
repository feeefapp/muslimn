import 'dart:io';

import 'package:muslimn/src/app/app_info.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the version shown in About equals pubspec.yaml', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version:'));
    final version = line.split(':').last.trim().split('+').first;
    expect(appVersion, version);
  });
}

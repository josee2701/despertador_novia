import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el manifest declara los receptores del recordatorio', () {
    final m = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(m, contains('com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver'));
    expect(m, contains('com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver'));
  });
}

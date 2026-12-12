import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards settings in the Android and iPhone project files that the app
/// depends on but no Dart test would notice.
void main() {
  final manifest =
      File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

  test('Release builds may use the internet (for Gemini and Groq)', () {
    expect(manifest, contains('android.permission.INTERNET'));
  });

  test('Encrypted data is not sent to cloud backups', () {
    expect(manifest, contains('android:allowBackup="false"'));
  });

  test('App name is AURIX on Android and iPhone', () {
    expect(manifest, contains('android:label="AURIX"'));
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist, contains('<string>AURIX</string>'));
  });

  test('Voice permissions are declared on Android and iPhone', () {
    expect(manifest, contains('android.permission.RECORD_AUDIO'));
    expect(manifest, contains('android.speech.RecognitionService'));
    expect(manifest, contains('android.intent.action.TTS_SERVICE'));
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist, contains('NSMicrophoneUsageDescription'));
    expect(plist, contains('NSSpeechRecognitionUsageDescription'));
  });

  test('Reminders can ring on time, after a restart, on Android 9 to 16', () {
    for (final p in [
      'POST_NOTIFICATIONS',
      'SCHEDULE_EXACT_ALARM',
      'RECEIVE_BOOT_COMPLETED',
    ]) {
      expect(manifest, contains('android.permission.$p'));
    }
    expect(manifest, contains('ScheduledNotificationReceiver'));
    expect(manifest, contains('ScheduledNotificationBootReceiver'));
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('isCoreLibraryDesugaringEnabled = true'));
    expect(gradle, contains('desugar_jdk_libs'));
  });

  test('App lock can use fingerprint, face or the phone PIN', () {
    expect(manifest, contains('android.permission.USE_BIOMETRIC'));
    final activity = File(
      'android/app/src/main/kotlin/com/baibhav/aurix/MainActivity.kt',
    ).readAsStringSync();
    expect(activity, contains('FlutterFragmentActivity'));
    expect(activity, contains('FLAG_SECURE'));
    for (final dir in ['values', 'values-night', 'values-v31',
        'values-night-v31']) {
      final styles = File('android/app/src/main/res/$dir/styles.xml')
          .readAsStringSync();
      expect(styles, contains('Theme.AppCompat'), reason: dir);
    }
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist, contains('NSFaceIDUsageDescription'));
  });

  test('Contacts can be read for "call Papa" on Android and iPhone', () {
    expect(manifest, contains('android.permission.READ_CONTACTS'));
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist, contains('NSContactsUsageDescription'));
  });

  test('Phone calendar can be read on Android and iPhone', () {
    expect(manifest, contains('android.permission.READ_CALENDAR'));
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist, contains('NSCalendarsFullAccessUsageDescription'));
    expect(plist, contains('NSCalendarsUsageDescription'));
    final activity = File(
      'android/app/src/main/kotlin/com/baibhav/aurix/MainActivity.kt',
    ).readAsStringSync();
    expect(activity, contains('aurix/calendar'));
    final app = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    expect(app, contains('aurix/calendar'));
  });

  test('The home-screen widget is declared on Android', () {
    expect(manifest, contains('.AurixWidgetProvider'));
    expect(manifest, contains('android.appwidget.provider'));
    expect(File('android/app/src/main/res/xml/aurix_widget_info.xml')
        .existsSync(), isTrue);
    final layout = File('android/app/src/main/res/layout/aurix_widget.xml')
        .readAsStringSync();
    expect(layout, contains('widget_lines'));
    final provider = File(
      'android/app/src/main/kotlin/com/baibhav/aurix/AurixWidgetProvider.kt',
    ).readAsStringSync();
    expect(provider, contains('flutter.widget.lines'));
  });
}

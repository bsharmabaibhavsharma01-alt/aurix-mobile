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
}

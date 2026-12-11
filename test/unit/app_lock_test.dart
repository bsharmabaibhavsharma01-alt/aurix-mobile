import 'package:aurix/core/security/app_lock.dart';
import 'package:aurix/core/settings/settings_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_lock.dart';

void main() {
  late FakeDeviceAuth auth;
  late FakeSecureScreen screen;
  late DateTime now;

  Future<ProviderContainer> make([Map<String, Object> prefs = const {}]) async {
    SharedPreferences.setMockInitialValues(prefs);
    final p = await SharedPreferences.getInstance();
    auth = FakeDeviceAuth();
    screen = FakeSecureScreen();
    now = DateTime(2026, 12, 11, 10);
    final c = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(p),
      deviceAuthProvider.overrideWithValue(auth),
      secureScreenProvider.overrideWithValue(screen),
      appLockClockProvider.overrideWithValue(() => now),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('Turning the lock on needs a screen lock and the owner', () async {
    final c = await make();
    final lock = c.read(appLockProvider.notifier);
    auth.hasLock = false;
    expect(await lock.setEnabled(true), LockChange.noScreenLock);
    expect(c.read(appLockProvider).enabled, isFalse);

    auth.hasLock = true;
    auth.passes = false;
    expect(await lock.setEnabled(true), LockChange.notConfirmed);
    expect(c.read(appLockProvider).enabled, isFalse);

    auth.passes = true;
    expect(await lock.setEnabled(true), LockChange.done);
    expect(c.read(appLockProvider).enabled, isTrue);
    expect(c.read(appLockProvider).locked, isFalse);
    expect(c.read(sharedPreferencesProvider).getBool('lock.enabled'), isTrue);

    // Turning it off also asks, so someone else cannot just switch it off.
    auth.passes = false;
    expect(await lock.setEnabled(false), LockChange.notConfirmed);
    expect(c.read(appLockProvider).enabled, isTrue);
  });

  test('A fresh start with the lock on begins locked', () async {
    final c = await make({'lock.enabled': true});
    expect(c.read(appLockProvider).locked, isTrue);
    auth.passes = false;
    expect(await c.read(appLockProvider.notifier).unlock(), isFalse);
    expect(c.read(appLockProvider).locked, isTrue);
    auth.passes = true;
    expect(await c.read(appLockProvider.notifier).unlock(), isTrue);
    expect(c.read(appLockProvider).locked, isFalse);
    expect(auth.asked.last, 'Unlock AURIX');
  });

  test('Locks right away, or after the chosen time away', () async {
    final c = await make({'lock.enabled': true});
    final lock = c.read(appLockProvider.notifier);
    await lock.unlock();

    lock.left();
    expect(c.read(appLockProvider).locked, isTrue, reason: 'right away');
    await lock.unlock();

    await lock.setAfter(LockAfter.oneMinute);
    lock.left();
    now = now.add(const Duration(seconds: 20));
    lock.returned();
    expect(c.read(appLockProvider).locked, isFalse, reason: 'only 20 s');

    lock.left();
    now = now.add(const Duration(minutes: 2));
    lock.returned();
    expect(c.read(appLockProvider).locked, isTrue);
    expect(c.read(sharedPreferencesProvider).getString('lock.after'),
        'oneMinute');
  });

  test('Nothing locks when App lock is off', () async {
    final c = await make();
    final lock = c.read(appLockProvider.notifier);
    lock.left();
    now = now.add(const Duration(hours: 1));
    lock.returned();
    expect(c.read(appLockProvider).locked, isFalse);
    expect(await lock.unlock(), isTrue);
    expect(auth.asked, isEmpty);
  });

  test('Hide in recent apps sets the secure screen and is remembered',
      () async {
    final c = await make();
    await c.read(appLockProvider.notifier).setHideInRecents(true);
    expect(screen.on, isTrue);
    expect(c.read(appLockProvider).hideInRecents, isTrue);

    final again = await make({'lock.hideRecents': true});
    expect(again.read(appLockProvider).hideInRecents, isTrue);
    expect(screen.on, isTrue, reason: 'set again on start');
  });

  test('Unknown lock-after names fall back to right away', () {
    expect(LockAfter.fromName('weird'), LockAfter.now);
    expect(LockAfter.fromName(null), LockAfter.now);
  });
}

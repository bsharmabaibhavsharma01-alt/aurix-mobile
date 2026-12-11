import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../settings/settings_controller.dart';

/// Checks that the person holding the phone is its owner: fingerprint,
/// face, or the phone's own PIN, pattern or password.
abstract interface class DeviceAuth {
  /// The phone has a screen lock or biometrics that can be used.
  Future<bool> available();

  /// Shows the phone's own unlock prompt. True when it passed.
  Future<bool> check(String reason);
}

class LocalDeviceAuth implements DeviceAuth {
  LocalDeviceAuth([LocalAuthentication? auth])
      : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> available() async {
    try {
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> check(String reason) async {
    try {
      // biometricOnly false: the phone's PIN also works, so nobody is
      // locked out when a finger is wet or the face is not recognised.
      return await _auth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }
}

final deviceAuthProvider = Provider<DeviceAuth>((ref) => LocalDeviceAuth());

/// Blocks screenshots and the app-switcher preview (Android only; iPhone
/// already blurs nothing by itself, so this is a no-op there).
abstract interface class SecureScreen {
  Future<void> set(bool on);
}

class ChannelSecureScreen implements SecureScreen {
  static const _channel = MethodChannel('aurix/secure');

  @override
  Future<void> set(bool on) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('setSecure', on);
    } catch (_) {
      // Older builds without the channel: nothing to do.
    }
  }
}

final secureScreenProvider =
    Provider<SecureScreen>((ref) => ChannelSecureScreen());

/// How long AURIX may sit in the background before it asks again.
enum LockAfter {
  now(Duration.zero, 'Right away'),
  oneMinute(Duration(minutes: 1), 'After 1 minute'),
  fiveMinutes(Duration(minutes: 5), 'After 5 minutes');

  const LockAfter(this.wait, this.label);
  final Duration wait;
  final String label;

  static LockAfter fromName(String? name) => LockAfter.values.firstWhere(
        (v) => v.name == name,
        orElse: () => LockAfter.now,
      );
}

@immutable
class AppLockState {
  const AppLockState({
    this.enabled = false,
    this.hideInRecents = false,
    this.after = LockAfter.now,
    this.locked = false,
  });

  final bool enabled;
  final bool hideInRecents;
  final LockAfter after;

  /// The lock screen is showing right now.
  final bool locked;

  AppLockState copyWith({
    bool? enabled,
    bool? hideInRecents,
    LockAfter? after,
    bool? locked,
  }) =>
      AppLockState(
        enabled: enabled ?? this.enabled,
        hideInRecents: hideInRecents ?? this.hideInRecents,
        after: after ?? this.after,
        locked: locked ?? this.locked,
      );
}

final appLockClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

final appLockProvider =
    NotifierProvider<AppLockController, AppLockState>(AppLockController.new);

class AppLockController extends Notifier<AppLockState> {
  static const _kEnabled = 'lock.enabled';
  static const _kHide = 'lock.hideRecents';
  static const _kAfter = 'lock.after';

  DateTime? _leftAt;

  /// The phone's own unlock prompt is showing. Its PIN screen can push
  /// AURIX into the background, which must not lock the app again.
  bool _checking = false;

  Future<bool> _check(String reason) async {
    _checking = true;
    try {
      return await ref.read(deviceAuthProvider).check(reason);
    } finally {
      _checking = false;
      _leftAt = null;
    }
  }

  @override
  AppLockState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final enabled = prefs.getBool(_kEnabled) ?? false;
    final hide = prefs.getBool(_kHide) ?? false;
    if (hide) ref.read(secureScreenProvider).set(true);
    return AppLockState(
      enabled: enabled,
      hideInRecents: hide,
      after: LockAfter.fromName(prefs.getString(_kAfter)),
      // A fresh start always asks when the lock is on.
      locked: enabled,
    );
  }

  /// Turns the lock on only after the phone confirms it is the owner, so
  /// nobody can lock themselves out of their own app by mistake.
  Future<LockChange> setEnabled(bool on) async {
    final auth = ref.read(deviceAuthProvider);
    if (on) {
      if (!await auth.available()) return LockChange.noScreenLock;
      if (!await _check('Confirm it is you to turn on App lock')) {
        return LockChange.notConfirmed;
      }
    } else {
      if (!await _check('Confirm it is you to turn off App lock')) {
        return LockChange.notConfirmed;
      }
    }
    await ref.read(sharedPreferencesProvider).setBool(_kEnabled, on);
    state = state.copyWith(enabled: on, locked: false);
    return LockChange.done;
  }

  Future<void> setHideInRecents(bool on) async {
    await ref.read(sharedPreferencesProvider).setBool(_kHide, on);
    await ref.read(secureScreenProvider).set(on);
    state = state.copyWith(hideInRecents: on);
  }

  Future<void> setAfter(LockAfter after) async {
    await ref.read(sharedPreferencesProvider).setString(_kAfter, after.name);
    state = state.copyWith(after: after);
  }

  /// The app went to the background.
  void left() {
    if (!state.enabled || _checking) return;
    _leftAt = ref.read(appLockClockProvider)();
    if (state.after == LockAfter.now) state = state.copyWith(locked: true);
  }

  /// The app came back.
  void returned() {
    final at = _leftAt;
    _leftAt = null;
    if (!state.enabled || at == null || state.locked) return;
    final away = ref.read(appLockClockProvider)().difference(at);
    if (away >= state.after.wait) state = state.copyWith(locked: true);
  }

  Future<bool> unlock() async {
    if (!state.locked) return true;
    final ok = await _check('Unlock AURIX');
    if (ok && ref.mounted) state = state.copyWith(locked: false);
    return ok;
  }
}

enum LockChange { done, notConfirmed, noScreenLock }

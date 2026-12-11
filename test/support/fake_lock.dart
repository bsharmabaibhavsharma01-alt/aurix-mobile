import 'package:aurix/core/security/app_lock.dart';

/// Stands in for the phone's fingerprint / PIN prompt.
class FakeDeviceAuth implements DeviceAuth {
  FakeDeviceAuth({this.hasLock = true, this.passes = true});

  bool hasLock;
  bool passes;
  final List<String> asked = [];

  @override
  Future<bool> available() async => hasLock;

  @override
  Future<bool> check(String reason) async {
    asked.add(reason);
    return passes;
  }
}

class FakeSecureScreen implements SecureScreen {
  bool? on;

  @override
  Future<void> set(bool on) async => this.on = on;
}

import 'dart:typed_data';

import 'package:cofre/core/platform/biometric_gate.dart';
import 'package:cofre/core/platform/haptics.dart';
import 'package:cofre/core/platform/key_vault.dart';

class FakeBiometricGate implements BiometricGate {
  FakeBiometricGate({
    this.deviceSecure = true,
    this.strength = BiometricStrength.strong,
    this.result = AuthResult.success,
  });

  bool deviceSecure;
  BiometricStrength strength;
  AuthResult result;
  int prompts = 0;

  @override
  Future<AuthCapabilities> capabilities() async => AuthCapabilities(
    deviceSecure: deviceSecure,
    biometricStrength: strength,
    biometricTypes: strength == BiometricStrength.none ? [] : ['fingerprint'],
  );

  @override
  Future<AuthResult> authenticate(String reason) async {
    prompts++;
    return result;
  }
}

/// In-memory Keystore stand-in. [invalidate] simulates a new fingerprint
/// being enrolled; [cancelNext] simulates the user dismissing the prompt.
class FakeKeyVault implements KeyVault {
  FakeKeyVault({this.authOnRead = true});

  @override
  final bool authOnRead;

  Uint8List? _key;
  bool _invalidated = false;
  bool cancelNext = false;
  int reads = 0;

  void invalidate() => _invalidated = true;

  Uint8List? get stored => _key;

  @override
  Future<Uint8List?> readKey() async {
    reads++;
    if (cancelNext) {
      cancelNext = false;
      throw const KeyAccessCancelledException();
    }
    if (_invalidated) throw const KeyInvalidatedException('test');
    return _key == null ? null : Uint8List.fromList(_key!);
  }

  @override
  Future<void> writeKey(Uint8List key) async {
    _key = Uint8List.fromList(key);
    _invalidated = false;
  }

  @override
  Future<void> deleteKey() async {
    _key = null;
    _invalidated = false;
  }
}

enum HapticEvent { light, selection, error }

/// Records every haptic in order instead of moving a motor.
class FakeHaptics implements Haptics {
  final events = <HapticEvent>[];

  @override
  void light() => events.add(HapticEvent.light);

  @override
  void selection() => events.add(HapticEvent.selection);

  @override
  void error() => events.add(HapticEvent.error);
}

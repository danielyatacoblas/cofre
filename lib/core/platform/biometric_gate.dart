import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

enum BiometricStrength { none, weak, strong }

/// What the device offers for user authentication.
class AuthCapabilities {
  const AuthCapabilities({
    required this.deviceSecure,
    required this.biometricStrength,
    required this.biometricTypes,
  });

  /// The device has a screen lock (PIN, pattern, password or biometrics).
  final bool deviceSecure;
  final BiometricStrength biometricStrength;
  final List<String> biometricTypes;
}

enum AuthResult { success, cancelled, failed, lockedOut, notAvailable }

/// User-presence check. Real implementation uses `local_auth`; tests use a
/// fake.
abstract interface class BiometricGate {
  Future<AuthCapabilities> capabilities();
  Future<AuthResult> authenticate(String reason);
}

class LocalAuthBiometricGate implements BiometricGate {
  LocalAuthBiometricGate([LocalAuthentication? auth])
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<AuthCapabilities> capabilities() async {
    try {
      final supported = await _auth.isDeviceSupported();
      final types = await _auth.getAvailableBiometrics();
      final strength = types.contains(BiometricType.strong)
          ? BiometricStrength.strong
          : types.isNotEmpty
          ? BiometricStrength.weak
          : BiometricStrength.none;
      return AuthCapabilities(
        deviceSecure: supported,
        biometricStrength: strength,
        biometricTypes: [for (final t in types) t.name],
      );
    } on PlatformException {
      return const AuthCapabilities(
        deviceSecure: false,
        biometricStrength: BiometricStrength.none,
        biometricTypes: [],
      );
    }
  }

  @override
  Future<AuthResult> authenticate(String reason) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
      return ok ? AuthResult.success : AuthResult.failed;
    } on LocalAuthException catch (e) {
      switch (e.code) {
        case LocalAuthExceptionCode.temporaryLockout:
        case LocalAuthExceptionCode.biometricLockout:
          return AuthResult.lockedOut;
        case LocalAuthExceptionCode.noBiometricHardware:
        case LocalAuthExceptionCode.noCredentialsSet:
          return AuthResult.notAvailable;
        case LocalAuthExceptionCode.userCanceled:
        case LocalAuthExceptionCode.systemCanceled:
          return AuthResult.cancelled;
        default:
          return AuthResult.failed;
      }
    }
  }
}

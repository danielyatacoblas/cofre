import 'package:flutter/services.dart';

/// Toggles Android FLAG_SECURE (blocks screenshots, screen recording and the
/// preview in the app switcher). No-op on other platforms.
abstract interface class SecureScreen {
  Future<void> setSecure(bool enabled);
}

class MethodChannelSecureScreen implements SecureScreen {
  static const _channel = MethodChannel('cofre/secure_screen');

  @override
  Future<void> setSecure(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setSecure', enabled);
    } on MissingPluginException {
      // iOS / tests: not implemented.
    }
  }
}

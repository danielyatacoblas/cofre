import 'dart:async';

import 'package:flutter/services.dart';

/// Tactile feedback for key actions. Screens call this interface, never
/// [HapticFeedback] directly, so tests can record what was felt.
///
/// Calls are fire and forget: feedback never delays the action itself.
abstract interface class Haptics {
  /// Light impact: expense or template saved, vault unlocked, tag logged.
  void light();

  /// Selection click: segmented control or category pick.
  void selection();

  /// Heavy pattern: failed unlock, OCR failure, wrong recovery phrase.
  void error();
}

/// The device motor through Flutter's [HapticFeedback].
class SystemHaptics implements Haptics {
  const SystemHaptics();

  @override
  void light() => _run(HapticFeedback.lightImpact);

  @override
  void selection() => _run(HapticFeedback.selectionClick);

  @override
  void error() => _run(() async {
    // Heavy hit plus the system vibration: clearly different from light.
    await HapticFeedback.heavyImpact();
    await HapticFeedback.vibrate();
  });

  /// Best effort: a missing motor never breaks the action that triggered it.
  static void _run(Future<void> Function() feedback) {
    unawaited(() async {
      try {
        await feedback();
      } catch (_) {}
    }());
  }
}

/// Used when the user turns vibration off.
class SilentHaptics implements Haptics {
  const SilentHaptics();

  @override
  void light() {}

  @override
  void selection() {}

  @override
  void error() {}
}

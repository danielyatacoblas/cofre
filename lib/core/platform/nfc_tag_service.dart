import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:nfc_manager/ndef_record.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'package:nfc_manager/nfc_manager_ios.dart';

import '../../features/nfc/domain/nfc_uri.dart';

enum NfcState { enabled, disabled, unsupported }

class NfcTagException implements Exception {
  const NfcTagException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Reads and writes Cofre's own NDEF tags. It never talks to payment cards:
/// only the NDEF technology is used, and any tag without NDEF is rejected.
abstract interface class NfcTagService {
  Future<NfcState> state();

  /// Waits for one tag and returns the first URI record, or null if the tag
  /// has no URI record.
  Future<String?> readUri({Duration timeout});

  /// Waits for one tag and writes a single URI record to it.
  Future<void> writeUri(String uri, {Duration timeout});

  Future<void> cancel();
}

class NfcManagerTagService implements NfcTagService {
  NfcManager get _nfc => NfcManager.instance;

  @override
  Future<NfcState> state() async {
    try {
      return switch (await _nfc.checkAvailability()) {
        NfcAvailability.enabled => NfcState.enabled,
        NfcAvailability.disabled => NfcState.disabled,
        NfcAvailability.unsupported => NfcState.unsupported,
      };
    } catch (_) {
      return NfcState.unsupported;
    }
  }

  @override
  Future<String?> readUri({Duration timeout = const Duration(seconds: 30)}) =>
      _withTag(
        alert: 'Acerca tu etiqueta Cofre',
        timeout: timeout,
        action: (tag) async {
          final message = await _read(tag);
          for (final r in message?.records ?? const <NdefRecord>[]) {
            if (r.typeNameFormat == TypeNameFormat.wellKnown &&
                utf8.decode(r.type, allowMalformed: true) ==
                    NdefUriCodec.type) {
              return NdefUriCodec.decodePayload(r.payload);
            }
          }
          return null;
        },
      );

  @override
  Future<void> writeUri(
    String uri, {
    Duration timeout = const Duration(seconds: 30),
  }) => _withTag(
    alert: 'Acerca la etiqueta para escribirla',
    timeout: timeout,
    action: (tag) async {
      final message = NdefMessage(
        records: [
          NdefRecord(
            typeNameFormat: TypeNameFormat.wellKnown,
            type: Uint8List.fromList(utf8.encode(NdefUriCodec.type)),
            identifier: Uint8List(0),
            payload: NdefUriCodec.encodePayload(uri),
          ),
        ],
      );
      if (Platform.isAndroid) {
        final ndef = NdefAndroid.from(tag);
        if (ndef == null) throw const NfcTagException(_notNdef);
        if (!ndef.isWritable) {
          throw const NfcTagException('La etiqueta es de solo lectura.');
        }
        await ndef.writeNdefMessage(message);
      } else {
        final ndef = NdefIos.from(tag);
        if (ndef == null) throw const NfcTagException(_notNdef);
        await ndef.writeNdef(message);
      }
    },
  );

  static const _notNdef =
      'Esta etiqueta no es NDEF. Cofre solo usa etiquetas NDEF propias.';

  Future<NdefMessage?> _read(NfcTag tag) async {
    if (Platform.isAndroid) {
      final ndef = NdefAndroid.from(tag);
      if (ndef == null) throw const NfcTagException(_notNdef);
      return ndef.cachedNdefMessage ?? await ndef.getNdefMessage();
    }
    final ndef = NdefIos.from(tag);
    if (ndef == null) throw const NfcTagException(_notNdef);
    return ndef.readNdef();
  }

  Future<T> _withTag<T>({
    required String alert,
    required Duration timeout,
    required Future<T> Function(NfcTag tag) action,
  }) async {
    final done = Completer<T>();
    await _nfc.startSession(
      pollingOptions: {NfcPollingOption.iso14443, NfcPollingOption.iso15693},
      alertMessageIos: alert,
      noPlatformSoundsAndroid: false,
      onDiscovered: (tag) async {
        try {
          final result = await action(tag);
          if (!done.isCompleted) done.complete(result);
          await _nfc.stopSession(alertMessageIos: 'Listo');
        } catch (e) {
          if (!done.isCompleted) done.completeError(e);
          await _nfc.stopSession(errorMessageIos: '$e');
        }
      },
    );
    try {
      return await done.future.timeout(timeout);
    } on TimeoutException {
      await _nfc.stopSession();
      throw const NfcTagException('No se detectó ninguna etiqueta.');
    }
  }

  @override
  Future<void> cancel() async {
    try {
      await _nfc.stopSession();
    } catch (_) {}
  }
}

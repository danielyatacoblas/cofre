import 'dart:convert';
import 'dart:typed_data';

/// Cofre tags hold a single NDEF URI record: `cofre://gasto?t=<uuid v4>`.
/// The UUID is random; amount, category and merchant live in the vault, so a
/// lost or cloned tag reveals nothing.
class CofreTagUri {
  CofreTagUri._();

  static const scheme = 'cofre';
  static const host = 'gasto';

  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  static String build(String tagUuid) {
    if (!_uuid.hasMatch(tagUuid)) {
      throw ArgumentError.value(tagUuid, 'tagUuid', 'not a UUID v4');
    }
    return '$scheme://$host?t=$tagUuid';
  }

  /// Returns the tag UUID, or null for anything that is not a Cofre tag.
  static String? parse(String? uri) {
    if (uri == null || uri.length > 128) return null;
    final u = Uri.tryParse(uri.trim());
    if (u == null || u.scheme != scheme || u.host != host) return null;
    if (u.path.isNotEmpty && u.path != '/') return null;
    final t = u.queryParameters['t']?.toLowerCase();
    if (t == null || !_uuid.hasMatch(t)) return null;
    return t;
  }

  /// Route inside the app for one tag read. [nonce] makes it single-use: if
  /// the route is shown again (e.g. restored after a lock/unlock), no second
  /// expense is created.
  static String route(String tagUuid, String nonce) =>
      '/gasto?t=$tagUuid&n=$nonce';
}

/// NDEF well-known URI record ("U") helpers, per the NFC Forum URI RTD.
/// Prefix code 0x00 = no abbreviation (our scheme has none).
class NdefUriCodec {
  NdefUriCodec._();

  static const type = 'U';

  static Uint8List encodePayload(String uri) =>
      Uint8List.fromList([0x00, ...utf8.encode(uri)]);

  /// Decodes a URI record payload, expanding the standard prefixes.
  static String? decodePayload(Uint8List payload) {
    if (payload.isEmpty) return null;
    final code = payload[0];
    if (code >= _prefixes.length) return null;
    try {
      return _prefixes[code] + utf8.decode(payload.sublist(1));
    } on FormatException {
      return null;
    }
  }

  static const _prefixes = [
    '',
    'http://www.',
    'https://www.',
    'http://',
    'https://',
    'tel:',
    'mailto:',
    'ftp://anonymous:anonymous@',
    'ftp://ftp.',
    'ftps://',
    'sftp://',
    'smb://',
    'nfs://',
    'ftp://',
    'dav://',
    'news:',
    'telnet://',
    'imap:',
    'rtsp://',
    'urn:',
    'pop:',
    'sip:',
    'sips:',
    'tftp:',
    'btspp://',
    'btl2cap://',
    'btgoep://',
    'tcpobex://',
    'irdaobex://',
    'file://',
    'urn:epc:id:',
    'urn:epc:tag:',
    'urn:epc:pat:',
    'urn:epc:raw:',
    'urn:epc:',
    'urn:nfc:',
  ];
}

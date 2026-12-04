import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../features/nfc/domain/nfc_uri.dart';

/// Turns `cofre://gasto?t=<uuid>` (from an NFC tag read by the OS, with the
/// app open or closed) into an in-app route. The router's unlock guard runs
/// first, so the expense is created only after the vault is open.
class DeepLinks {
  DeepLinks(this._router, {Stream<Uri>? source})
    : _source = source ?? AppLinks().uriLinkStream;

  final GoRouter _router;
  final Stream<Uri> _source;
  StreamSubscription<Uri>? _sub;

  void start() {
    _sub = _source.listen(handle, onError: (_) {});
  }

  /// Returns true if the link was a valid Cofre tag link.
  bool handle(Uri uri) {
    final uuid = CofreTagUri.parse(uri.toString());
    if (uuid == null) return false;
    _router.go(CofreTagUri.route(uuid, const Uuid().v4()));
    return true;
  }

  Future<void> dispose() async => _sub?.cancel();
}

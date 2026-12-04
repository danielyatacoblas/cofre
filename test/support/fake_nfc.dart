import 'package:cofre/core/platform/nfc_tag_service.dart';

class FakeNfcService implements NfcTagService {
  FakeNfcService({this.nfcState = NfcState.enabled, this.nextRead});

  NfcState nfcState;
  String? nextRead;
  Object? nextError;
  final written = <String>[];

  @override
  Future<NfcState> state() async => nfcState;

  @override
  Future<String?> readUri({
    Duration timeout = const Duration(seconds: 30),
  }) async {
    if (nextError != null) throw nextError!;
    return nextRead;
  }

  @override
  Future<void> writeUri(
    String uri, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    if (nextError != null) throw nextError!;
    written.add(uri);
  }

  @override
  Future<void> cancel() async {}
}

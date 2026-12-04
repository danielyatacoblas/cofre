import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/platform/nfc_tag_service.dart';
import '../../vault/presentation/vault_controller.dart';
import '../data/nfc_repository.dart';

final nfcTagServiceProvider = Provider<NfcTagService>(
  (ref) => NfcManagerTagService(),
);

final nfcRepositoryProvider = Provider<NfcRepository>(
  (ref) => NfcRepository(ref.watch(databaseProvider)),
);

final nfcStateProvider = FutureProvider<NfcState>(
  (ref) => ref.watch(nfcTagServiceProvider).state(),
);

final nfcTemplatesProvider = StreamProvider<List<NfcTemplateRow>>(
  (ref) => ref.watch(nfcRepositoryProvider).watchTemplates(),
);

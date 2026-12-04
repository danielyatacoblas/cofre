import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/file_gateway.dart';
import '../../vault/presentation/vault_controller.dart';
import '../domain/backup_service.dart';

final fileGatewayProvider = Provider<FileGateway>((ref) => SystemFileGateway());

final backupServiceProvider = FutureProvider<BackupService>((ref) async {
  return BackupService(
    vault: await ref.watch(vaultServiceProvider.future),
    keyVault: ref.watch(keyVaultProvider),
  );
});

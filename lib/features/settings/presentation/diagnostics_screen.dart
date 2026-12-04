import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/design/tokens.dart';
import '../../../core/platform/biometric_gate.dart';
import '../../../core/platform/nfc_tag_service.dart';
import '../../nfc/presentation/nfc_providers.dart';
import '../../vault/presentation/vault_controller.dart';
import '../data/metrics_repository.dart';
import '../domain/diagnostics.dart';

class DiagnosticsData {
  const DiagnosticsData({
    required this.auth,
    required this.nfc,
    required this.cipher,
    required this.stats,
  });
  final AuthCapabilities auth;
  final NfcState nfc;
  final String cipher;
  final Map<String, MetricStats?> stats;
}

const metricLabels = {
  'unlock_ms': 'Apertura cifrada (biometría OK → 1ª consulta)',
  'cold_start_ms': 'Arranque en frío → pantalla de desbloqueo',
  'ocr_ms': 'OCR por recibo',
  'nfc_ms': 'Toque NFC → gasto guardado',
};

final diagnosticsProvider = FutureProvider.autoDispose<DiagnosticsData>((
  ref,
) async {
  final db = ref.watch(databaseProvider);
  final metrics = MetricsRepository(db);
  final cipherRow = await db.customSelect('PRAGMA cipher;').get();
  return DiagnosticsData(
    auth: await ref.watch(biometricGateProvider).capabilities(),
    nfc: await ref.watch(nfcTagServiceProvider).state(),
    cipher: cipherRow.isEmpty
        ? '?'
        : cipherRow.first.data.values.first.toString(),
    stats: {for (final k in metricLabels.keys) k: await metrics.stats(k)},
  );
});

/// Shows detected hardware and the metrics measured on this device.
class DiagnosticsScreen extends ConsumerStatefulWidget {
  const DiagnosticsScreen({super.key, this.benchmarkDir});

  /// Injectable for tests.
  final Directory? benchmarkDir;

  @override
  ConsumerState<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends ConsumerState<DiagnosticsScreen> {
  String? _overhead;
  bool _measuring = false;

  Future<void> _measure() async {
    setState(() => _measuring = true);
    final dir = widget.benchmarkDir ?? await getTemporaryDirectory();
    final o = await measureEncryptionOverhead(dir);
    if (mounted) {
      setState(() {
        _measuring = false;
        _overhead = describeOverhead(o);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(diagnosticsProvider);
    final theme = Theme.of(context);
    Widget row(IconData icon, String title, String value, {bool ok = true}) =>
        ListTile(
          leading: Icon(
            icon,
            color: ok ? theme.colorScheme.primary : context.palette.warning,
          ),
          title: Text(title),
          subtitle: Text(value),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Diagnóstico')),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (d) => ListView(
          children: [
            const _Section('Hardware'),
            row(
              Icons.fingerprint,
              'Biometría',
              switch (d.auth.biometricStrength) {
                BiometricStrength.strong =>
                  'Fuerte (clase 3) · ${d.auth.biometricTypes.join(', ')}',
                BiometricStrength.weak =>
                  'Débil · ${d.auth.biometricTypes.join(', ')}',
                BiometricStrength.none => 'No registrada',
              },
              ok: d.auth.biometricStrength == BiometricStrength.strong,
            ),
            row(
              Icons.phonelink_lock,
              'Bloqueo de pantalla',
              d.auth.deviceSecure ? 'Configurado' : 'No configurado',
              ok: d.auth.deviceSecure,
            ),
            row(
              Icons.key,
              'Llave de la bóveda',
              defaultTargetPlatform == TargetPlatform.iOS
                  ? 'Keychain, ligada a la biometría actual o al código'
                  : 'Android Keystore (AES-GCM), autenticación por uso',
            ),
            row(Icons.nfc, 'NFC', switch (d.nfc) {
              NfcState.enabled => 'Disponible',
              NfcState.disabled => 'Apagado',
              NfcState.unsupported => 'No disponible',
            }, ok: d.nfc == NfcState.enabled),
            row(
              Icons.document_scanner_outlined,
              'Escáner de documentos',
              defaultTargetPlatform == TargetPlatform.android
                  ? 'ML Kit vía Google Play services'
                  : 'No disponible: cámara + OCR',
            ),
            const _Section('Privacidad'),
            row(
              Icons.lock,
              'Base de datos',
              'SQLite3MultipleCiphers · cifrado ${d.cipher}',
            ),
            row(
              Icons.cloud_off,
              'Red',
              'Sin permiso de Internet en Android: nada sale del equipo',
            ),
            const _Section('Métricas medidas en este equipo'),
            for (final e in metricLabels.entries)
              ListTile(
                key: Key('metric-${e.key}'),
                dense: true,
                title: Text(e.value),
                subtitle: Text(describeStats(d.stats[e.key], 'Muestras')),
              ),
            ListTile(
              key: const Key('metric-overhead'),
              title: const Text('Sobrecosto del cifrado'),
              subtitle: Text(
                _overhead ??
                    'Misma consulta con y sin cifrado (datos sintéticos)',
              ),
              trailing: _measuring
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : TextButton(
                      key: const Key('measure-overhead'),
                      onPressed: _measure,
                      child: const Text('Medir'),
                    ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}

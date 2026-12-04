import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/presentation/appearance_providers.dart';

import '../../../core/platform/receipt_capture.dart';
import '../domain/receipt_service.dart';
import 'receipt_providers.dart';

/// Pick how to photograph the receipt, then run OCR on the device.
class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _scan(CaptureSource source) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final photo = await ref.read(receiptCaptureProvider).capture(source);
      if (photo == null) {
        setState(() => _busy = false);
        return;
      }
      final scan = await ref.read(receiptServiceProvider).process(photo);
      if (!mounted) return;
      setState(() => _busy = false);
      await context.push('/scan/review', extra: scan);
    } on UnreadableImageException {
      _fail('No se pudo leer la imagen.');
    } catch (e) {
      _fail('El escaneo falló ($e).');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    ref.read(hapticsProvider).error();
    setState(() {
      _busy = false;
      _error = '$message Puedes registrar el gasto a mano.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sources = ref.read(receiptCaptureProvider).availableSources;
    Widget option(CaptureSource s) {
      final (icon, title, subtitle) = switch (s) {
        CaptureSource.documentScanner => (
          Icons.document_scanner,
          'Escanear documento',
          'Recorta y endereza el recibo (Android)',
        ),
        CaptureSource.camera => (
          Icons.photo_camera_outlined,
          'Tomar foto',
          'Cámara del sistema',
        ),
        CaptureSource.gallery => (
          Icons.photo_library_outlined,
          'Elegir de la galería',
          'Una foto que ya tienes',
        ),
      };
      return Card(
        child: ListTile(
          key: Key('scan-${s.name}'),
          enabled: !_busy,
          leading: Icon(icon, color: theme.colorScheme.primary),
          title: Text(title),
          subtitle: Text(subtitle),
          onTap: () => _scan(s),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Escanear recibo')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'El texto se lee en este teléfono. La foto pierde sus '
                  'metadatos (ubicación, modelo) y solo se guarda cifrada '
                  'si tú lo eliges.',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          for (final s in sources) ...[option(s), const SizedBox(height: 8)],
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 8),
                  Text('Leyendo el recibo…'),
                ],
              ),
            ),
          if (_error != null) ...[
            Text(
              _error!,
              key: const Key('scan-error'),
              style: TextStyle(color: theme.colorScheme.error),
            ),
            const SizedBox(height: 8),
          ],
          TextButton.icon(
            key: const Key('scan-manual'),
            onPressed: () => context.pushReplacement('/tx/new'),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Registrar a mano'),
          ),
        ],
      ),
    );
  }
}

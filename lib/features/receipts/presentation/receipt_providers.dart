import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/receipt_capture.dart';
import '../../../core/platform/text_recognizer.dart';
import '../../vault/presentation/vault_controller.dart';
import '../data/receipt_repository.dart';
import '../domain/receipt_service.dart';

final receiptCaptureProvider = Provider<ReceiptCapture>(
  (ref) => DeviceReceiptCapture(),
);

final textRecognizerProvider = Provider<TextRecognizer>(
  (ref) => MlKitTextRecognizer(),
);

final receiptServiceProvider = Provider<ReceiptService>(
  (ref) => ReceiptService(recognizer: ref.watch(textRecognizerProvider)),
);

final receiptRepositoryProvider = Provider<ReceiptRepository>(
  (ref) => ReceiptRepository(ref.watch(databaseProvider)),
);

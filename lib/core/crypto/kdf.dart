import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Argon2id parameters. Stored next to every wrapped key so they can be tuned
/// later without breaking existing vaults.
class KdfParams {
  const KdfParams({
    required this.memoryKib,
    required this.iterations,
    required this.parallelism,
  });

  /// OWASP 2023 minimum for Argon2id: m=19 MiB, t=2, p=1.
  static const KdfParams standard = KdfParams(
    memoryKib: 19456,
    iterations: 2,
    parallelism: 1,
  );

  /// Cheap parameters for unit tests only.
  static const KdfParams testing = KdfParams(
    memoryKib: 64,
    iterations: 1,
    parallelism: 1,
  );

  final int memoryKib;
  final int iterations;
  final int parallelism;

  Map<String, Object> toJson() => {
    'alg': 'argon2id',
    'm': memoryKib,
    't': iterations,
    'p': parallelism,
  };

  /// Stronger parameters for `.cofre` exports, which may leave the phone and
  /// are protected by a user-chosen password.
  static const KdfParams export = KdfParams(
    memoryKib: 65536,
    iterations: 3,
    parallelism: 1,
  );

  /// Parses untrusted JSON (e.g. a `.cofre` header). Rejects absurd values
  /// that could exhaust memory or CPU.
  factory KdfParams.fromJson(Map<String, Object?> json) {
    if (json['alg'] != 'argon2id') {
      throw FormatException('Unsupported KDF: ${json['alg']}');
    }
    final m = json['m'];
    final t = json['t'];
    final p = json['p'];
    if (m is! int || t is! int || p is! int) {
      throw const FormatException('Bad KDF parameters');
    }
    if (m < 8 || m > 262144 || t < 1 || t > 10 || p < 1 || p > 4) {
      throw const FormatException('KDF parameters out of range');
    }
    return KdfParams(memoryKib: m, iterations: t, parallelism: p);
  }
}

/// Derives a 256-bit key-encryption key from a passphrase.
Future<Uint8List> deriveKey(
  String passphrase,
  List<int> salt,
  KdfParams params,
) async {
  final algorithm = Argon2id(
    memory: params.memoryKib,
    iterations: params.iterations,
    parallelism: params.parallelism,
    hashLength: 32,
  );
  final key = await algorithm.deriveKeyFromPassword(
    password: passphrase,
    nonce: salt,
  );
  final bytes = Uint8List.fromList(await key.extractBytes());
  key.destroy();
  return bytes;
}

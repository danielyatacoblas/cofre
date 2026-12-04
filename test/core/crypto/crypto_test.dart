import 'dart:convert';

import 'package:cofre/core/crypto/kdf.dart';
import 'package:cofre/core/crypto/key_wrap.dart';
import 'package:cofre/core/crypto/recovery_phrase.dart';
import 'package:cofre/core/crypto/secure_random.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('secure_random', () {
    test('randomBytes has the right length and is not constant', () {
      final a = randomBytes(32);
      final b = randomBytes(32);
      expect(a, hasLength(32));
      expect(constantTimeEquals(a, b), isFalse);
    });

    test('hex round trip', () {
      final bytes = randomBytes(17);
      expect(fromHex(toHex(bytes)), bytes);
      expect(toHex([0, 15, 255]), '000fff');
      expect(() => fromHex('abc'), throwsFormatException);
    });

    test('wipe zeroes the buffer', () {
      final bytes = randomBytes(8);
      wipe(bytes);
      expect(bytes.every((b) => b == 0), isTrue);
    });
  });

  group('kdf', () {
    test('same passphrase and salt give the same key', () async {
      final salt = randomBytes(16);
      final a = await deriveKey('cofre', salt, KdfParams.testing);
      final b = await deriveKey('cofre', salt, KdfParams.testing);
      expect(a, b);
      expect(a, hasLength(32));
    });

    test('different salt or passphrase change the key', () async {
      final salt = randomBytes(16);
      final a = await deriveKey('cofre', salt, KdfParams.testing);
      final b = await deriveKey('cofre', randomBytes(16), KdfParams.testing);
      final c = await deriveKey('Cofre', salt, KdfParams.testing);
      expect(a, isNot(b));
      expect(a, isNot(c));
    });

    test('params serialize and reject unknown algorithms', () {
      final json = KdfParams.standard.toJson();
      final back = KdfParams.fromJson(json);
      expect(back.memoryKib, 19456);
      expect(back.iterations, 2);
      expect(
        () => KdfParams.fromJson({'alg': 'md5', 'm': 1, 't': 1, 'p': 1}),
        throwsFormatException,
      );
    });
  });

  test('KDF params from untrusted JSON are bounded', () {
    Map<String, Object> j(Object m, Object t, Object p) => {
      'alg': 'argon2id',
      'm': m,
      't': t,
      'p': p,
    };
    expect(KdfParams.fromJson(j(65536, 3, 1)).memoryKib, 65536);
    for (final bad in [
      j(1 << 30, 2, 1), // 1 TiB of memory
      j(19456, 1000, 1),
      j(19456, 2, 64),
      j(0, 2, 1),
      j('19456', 2, 1),
    ]) {
      expect(() => KdfParams.fromJson(bad), throwsFormatException);
    }
  });

  group('key wrap', () {
    test('wrap and unwrap the DEK with the right passphrase', () async {
      final dek = randomBytes(32);
      final wrapped = await WrappedKey.wrap(
        dek,
        'una frase',
        kdf: KdfParams.testing,
      );
      expect(await wrapped.unwrap('una frase'), dek);
    });

    test('wrong passphrase throws WrongPassphraseException', () async {
      final wrapped = await WrappedKey.wrap(
        randomBytes(32),
        'correcta',
        kdf: KdfParams.testing,
      );
      expect(
        () => wrapped.unwrap('incorrecta'),
        throwsA(isA<WrongPassphraseException>()),
      );
    });

    test('tampered ciphertext is rejected', () async {
      final wrapped = await WrappedKey.wrap(
        randomBytes(32),
        'frase',
        kdf: KdfParams.testing,
      );
      final sealed = wrapped.sealed..[20] ^= 0x01;
      final tampered = WrappedKey(
        kdf: wrapped.kdf,
        salt: wrapped.salt,
        sealed: sealed,
      );
      expect(
        () => tampered.unwrap('frase'),
        throwsA(isA<WrongPassphraseException>()),
      );
    });

    test('JSON round trip keeps it unwrappable', () async {
      final dek = randomBytes(32);
      final wrapped = await WrappedKey.wrap(dek, 'x', kdf: KdfParams.testing);
      final json = jsonDecode(jsonEncode(wrapped.toJson())) as Map;
      final back = WrappedKey.fromJson(json.cast<String, Object?>());
      expect(await back.unwrap('x'), dek);
    });

    test('aes-gcm uses a fresh nonce each time', () async {
      final key = randomBytes(32);
      final a = await aesGcmEncrypt([1, 2, 3], key);
      final b = await aesGcmEncrypt([1, 2, 3], key);
      expect(a, isNot(b));
      expect(await aesGcmDecrypt(a, key), [1, 2, 3]);
    });
  });

  group('recovery phrase', () {
    test('word list has 256 unique ascii words', () {
      const list = RecoveryPhrase.wordlist;
      expect(list, hasLength(256));
      expect(list.toSet(), hasLength(256));
      expect(list.every((w) => RegExp(r'^[a-z]{2,9}$').hasMatch(w)), isTrue);
    });

    test('generate gives 16 words that parse back', () {
      final phrase = RecoveryPhrase.generate();
      expect(phrase.words, hasLength(16));
      final parsed = RecoveryPhrase.tryParse(phrase.canonical);
      expect(parsed?.canonical, phrase.canonical);
    });

    test('parse tolerates case, accents, commas and extra spaces', () {
      final words = RecoveryPhrase.wordlist.take(16).toList();
      final messy = '  ${words.join(' ,  ').toUpperCase()}\n';
      expect(RecoveryPhrase.tryParse(messy)?.words, words);
      expect(RecoveryPhrase.normalize('Águila  OTOÑO'), 'aguila otono');
    });

    test('parse rejects wrong length or unknown words', () {
      final words = RecoveryPhrase.wordlist.take(15).toList();
      expect(RecoveryPhrase.tryParse(words.join(' ')), isNull);
      expect(RecoveryPhrase.tryParse('${words.join(' ')} zzzz'), isNull);
    });

    test('toString never leaks the words', () {
      final phrase = RecoveryPhrase.generate();
      expect(phrase.toString(), isNot(contains(phrase.words.first)));
    });
  });
}

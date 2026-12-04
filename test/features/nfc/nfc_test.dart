import 'dart:convert';
import 'dart:typed_data';

import 'package:cofre/core/db/database.dart';
import 'package:cofre/features/ledger/data/ledger_repository.dart';
import 'package:cofre/features/ledger/data/seed.dart';
import 'package:cofre/features/nfc/data/nfc_repository.dart';
import 'package:cofre/features/nfc/domain/nfc_uri.dart';
import 'package:flutter_test/flutter_test.dart';

const uuid = '3f2b8c1e-9d4a-4e6f-8a1b-2c3d4e5f6a7b';

void main() {
  group('CofreTagUri', () {
    test('build and parse round trip', () {
      final uri = CofreTagUri.build(uuid);
      expect(uri, 'cofre://gasto?t=$uuid');
      expect(CofreTagUri.parse(uri), uuid);
      expect(CofreTagUri.parse('cofre://gasto?t=${uuid.toUpperCase()}'), uuid);
    });

    test('rejects anything that is not a Cofre tag', () {
      for (final bad in [
        null,
        '',
        'https://gasto?t=$uuid',
        'cofre://otro?t=$uuid',
        'cofre://gasto/x?t=$uuid',
        'cofre://gasto?t=no-es-uuid',
        'cofre://gasto?t=3f2b8c1e-9d4a-1e6f-8a1b-2c3d4e5f6a7b', // v1
        'cofre://gasto',
        'cofre://gasto?t=$uuid&${'x' * 200}',
      ]) {
        expect(CofreTagUri.parse(bad), isNull, reason: '$bad');
      }
      expect(() => CofreTagUri.build('x'), throwsArgumentError);
    });

    test('NDEF URI payload encode/decode', () {
      final payload = NdefUriCodec.encodePayload('cofre://gasto?t=$uuid');
      expect(payload.first, 0x00);
      expect(NdefUriCodec.decodePayload(payload), 'cofre://gasto?t=$uuid');
      final https = Uint8List.fromList([0x04, ...utf8.encode('example.org')]);
      expect(NdefUriCodec.decodePayload(https), 'https://example.org');
      expect(NdefUriCodec.decodePayload(Uint8List(0)), isNull);
      expect(NdefUriCodec.decodePayload(Uint8List.fromList([200, 65])), isNull);
    });
  });

  group('NfcRepository', () {
    late AppDatabase db;
    late NfcRepository repo;
    late DateTime now;
    late int account;
    late int coffee;

    setUp(() async {
      db = AppDatabase.memory();
      await seedDefaults(db);
      now = DateTime(2026, 12, 3, 8);
      repo = NfcRepository(db, clock: () => now);
      final ledger = LedgerRepository(db);
      account = (await ledger.watchAccounts().first).first.id;
      coffee = (await ledger.categories())
          .firstWhere((c) => c.name == 'Comida')
          .id;
    });
    tearDown(() => db.close());

    Future<NfcTemplateRow> template() => repo.create(
      name: 'Café',
      accountId: account,
      categoryId: coffee,
      amountCents: 650,
      merchant: 'Cafetería La Esquina',
    );

    test('create assigns a random UUID v4 usable in a tag', () async {
      final a = await template();
      final b = await template();
      expect(a.tagUuid, isNot(b.tagUuid));
      expect(CofreTagUri.parse(CofreTagUri.build(a.tagUuid)), a.tagUuid);
    });

    test('tap creates an NFC expense and records nfc_ms', () async {
      final t = await template();
      final r = await repo.registerTap(
        t.tagUuid,
        startedAt: Stopwatch()..start(),
      );
      expect(r.outcome, TapOutcome.created);
      final tx = await LedgerRepository(db).transaction(r.txId!);
      expect(tx!.amountCents, -650);
      expect(tx.source, TxSource.nfc);
      expect(tx.merchant, 'Cafetería La Esquina');
      expect((await repo.byUuid(t.tagUuid))!.lastUsed, now);
      expect((await db.select(db.metrics).get()).single.kind, 'nfc_ms');
    });

    test('a second read within 10 s is a duplicate', () async {
      final t = await template();
      await repo.registerTap(t.tagUuid);
      now = now.add(const Duration(seconds: 5));
      expect((await repo.registerTap(t.tagUuid)).outcome, TapOutcome.duplicate);
      now = now.add(const Duration(seconds: 30));
      expect((await repo.registerTap(t.tagUuid)).outcome, TapOutcome.created);
      expect(await db.select(db.transactions).get(), hasLength(2));
    });

    test('unknown and revoked tags are ignored', () async {
      expect((await repo.registerTap(uuid)).outcome, TapOutcome.unknownTag);
      final t = await template();
      await repo.revoke(t.id);
      expect((await repo.registerTap(t.tagUuid)).outcome, TapOutcome.revoked);
      expect(await db.select(db.transactions).get(), isEmpty);
      expect(await repo.watchTemplates().first, isEmpty);
    });

    test('rejects non-positive amounts', () async {
      expect(
        () => repo.create(
          name: 'x',
          accountId: account,
          categoryId: coffee,
          amountCents: 0,
        ),
        throwsArgumentError,
      );
    });
  });
}

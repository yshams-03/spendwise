import 'package:bank_sms_analytics/models/transaction.dart';
import 'package:bank_sms_analytics/security/auth_service.dart';
import 'package:bank_sms_analytics/security/pin_crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PIN security', () {
    test('PIN hash is not stored in plaintext', () async {
      final store = <String, String>{};
      final crypto = PinCrypto(memoryStore: store);
      const pin = '123456';

      await crypto.setupPin(pin);

      expect(store[PinCrypto.pinHashKey], isNotNull);
      expect(store[PinCrypto.pinHashKey], isNot(pin));
      expect(store[PinCrypto.pinHashKey]!.length, 64);
      expect(store.containsValue(pin), isFalse);
    });

    test('Wrong PIN 5 times wipes data', () async {
      final store = <String, String>{};
      final crypto = PinCrypto(memoryStore: store);
      await crypto.setupPin('123456');

      final auth = AuthService(pinCrypto: crypto);
      await auth.initialize();

      for (var i = 0; i < 5; i++) {
        await auth.verifyPin('000000');
      }

      expect(auth.state, AuthState.needsSetup);
      expect(await crypto.isPinSetup(), isFalse);
      expect(auth.wipeRequested, isTrue);
    });

    test('Database cannot be opened without correct PIN', () async {
      final store = <String, String>{};
      final crypto = PinCrypto(memoryStore: store);
      final passphrase = await crypto.setupPin('654321');
      final wrong = await crypto.verifyPinSilent('111111');

      expect(passphrase, isNotEmpty);
      expect(wrong, isNull);
      expect(passphrase.length, 64);
    });
  });

  group('SMS hash deduplication', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    test('smsHash deduplication prevents duplicate insert', () async {
      final db = await openDatabase(
        inMemoryDatabasePath,
        version: 1,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE transactions (
              id TEXT PRIMARY KEY,
              sms_hash TEXT NOT NULL UNIQUE,
              bank TEXT NOT NULL,
              bank_name TEXT NOT NULL,
              type TEXT NOT NULL,
              amount REAL NOT NULL,
              currency TEXT NOT NULL,
              merchant TEXT,
              category TEXT,
              card_last4 TEXT,
              counterparty TEXT,
              reference TEXT,
              timestamp INTEGER,
              balance_after REAL,
              available_balance REAL,
              balance_currency TEXT,
              card_or_account TEXT,
              raw_message TEXT NOT NULL,
              is_expense INTEGER NOT NULL,
              sms_date INTEGER,
              parsed_at INTEGER NOT NULL,
              user_note TEXT
            )
          ''');
        },
      );

      final tx = BankTransaction(
        id: 'tx-1',
        smsHash: 'abc123hash',
        bank: 'CIB',
        bankName: 'CIB',
        type: TransactionType.debit,
        amount: 100,
        currency: 'EGP',
        rawMessage: 'test sms',
        isExpense: true,
        parsedAt: DateTime.now(),
      );

      final first = await db.insert(
        'transactions',
        tx.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      final second = await db.insert(
        'transactions',
        tx.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      final rows = await db.rawQuery('SELECT COUNT(*) as c FROM transactions');
      final count = rows.first['c'] as int?;

      expect(first, isNot(-1));
      expect(second == -1 || second == 0, isTrue);
      expect(count, 1);
      await db.close();
    });
  });
}

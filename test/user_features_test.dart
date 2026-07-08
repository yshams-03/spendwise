import 'package:bank_sms_analytics/db/database_helper.dart';
import 'package:bank_sms_analytics/models/transaction.dart';
import 'package:bank_sms_analytics/parsers/merchant_normalizer.dart';
import 'package:bank_sms_analytics/services/category_service.dart';
import 'package:bank_sms_analytics/services/transaction_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Database> _openTestDb() async {
  return openDatabase(
    inMemoryDatabasePath,
    version: DatabaseHelper.schemaVersion,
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
      await db.execute('''
        CREATE TABLE category_overrides (
          transaction_id TEXT PRIMARY KEY,
          category TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE user_merchant_categories (
          merchant_key TEXT PRIMARY KEY,
          category TEXT NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
    },
  );
}

BankTransaction _tx({
  required String id,
  String? merchant,
  String? counterparty,
  String? category,
}) {
  return BankTransaction(
    id: id,
    smsHash: 'hash-$id',
    bank: 'CIB',
    bankName: 'CIB',
    type: TransactionType.debit,
    amount: 100,
    currency: 'EGP',
    merchant: merchant,
    counterparty: counterparty,
    category: category,
    rawMessage: 'test',
    isExpense: true,
    parsedAt: DateTime(2026, 7, 1),
    timestamp: DateTime(2026, 7, 1),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late DatabaseHelper helper;
  late TransactionRepository repository;

  setUp(() async {
    db = await _openTestDb();
    helper = DatabaseHelper.test(db);
    repository = TransactionRepository(db: helper);
  });

  test('setCategory stores merchant mapping for future transactions', () async {
    await db.insert('transactions', _tx(
      id: 'tx-1',
      merchant: 'ADWY KAMAL MOHAMED',
    ).toMap());

    await repository.setCategory('tx-1', 'Transfers');

    final key = merchantCategoryKey('ADWY KAMAL MOHAMED');
    expect(key, isNotNull);
    expect(await helper.getUserMerchantCategory(key!), 'Transfers');
  });

  test('applyLearnedCategories uses stored merchant mapping', () async {
    final key = merchantCategoryKey('ADWY KAMAL MOHAMED')!;
    await helper.upsertUserMerchantCategory(key, 'Transfers');

    final parsed = [
      _tx(id: 'tx-2', merchant: 'ADWY KAMAL MOHAMED'),
    ];
    final enriched = await repository.applyLearnedCategories(parsed);

    expect(enriched.single.category, 'Transfers');
  });

  test('setNote persists user note on transaction', () async {
    await db.insert('transactions', _tx(id: 'tx-3', merchant: 'Talabat').toMap());

    await repository.setNote('tx-3', 'Lunch with team');

    final saved = await helper.getTransactionById('tx-3');
    expect(saved?.userNote, 'Lunch with team');
  });
}

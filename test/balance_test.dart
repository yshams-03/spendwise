import 'package:bank_sms_analytics/data/sample_messages.dart';
import 'package:bank_sms_analytics/db/database_helper.dart';
import 'package:bank_sms_analytics/models/transaction.dart';
import 'package:bank_sms_analytics/parsers/bank2_parser.dart';
import 'package:bank_sms_analytics/parsers/cib_parser.dart';
import 'package:bank_sms_analytics/services/balance_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _msg2 =
    'IPN transfer sent with amount of EGP 20.00 from 5183 on 07/07 at 05:32 PM. Ref# 484bed07. For more details call 19700.';
const _msg7 =
    'تم إضافة تحويل لحظي لبطاقتكم مسبقة الدفع بمبلغ 10000.00 جم من YASSIN AHMED FOUAD SHAMSELDIN MOUSTAFA رقم مرجعي 937478492117 يوم 07-02 الساعة 15:59 للمزيد اتصل بـ 19623';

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
      await db.execute(
        'CREATE INDEX idx_transactions_card_date ON transactions(card_or_account, timestamp DESC)',
      );
      await db.execute('''
        CREATE TABLE sync_metadata (
          id INTEGER PRIMARY KEY CHECK (id = 1),
          last_sync_timestamp INTEGER,
          total_transactions INTEGER
        )
      ''');
      await db.insert('sync_metadata', {
        'id': 1,
        'last_sync_timestamp': null,
        'total_transactions': 0,
      });
    },
  );
}

BankTransaction _balanceTx({
  required String id,
  required double? balance,
  required String card,
  required int timestampMs,
  bool includeBalance = true,
}) {
  return BankTransaction(
    id: id,
    smsHash: id,
    bank: 'cib',
    bankName: 'CIB Bank',
    type: TransactionType.debit,
    amount: 100,
    currency: 'EGP',
    rawMessage: 'test $id',
    isExpense: true,
    parsedAt: DateTime.fromMillisecondsSinceEpoch(timestampMs),
    timestamp: DateTime.fromMillisecondsSinceEpoch(timestampMs),
    cardOrAccount: card,
    availableBalance: includeBalance ? balance : null,
    balanceCurrency: includeBalance ? 'EGP' : null,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final cib = CibParser();
  final arabic = Bank2Parser();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('CIB purchase extracts balance 4997.46 and card 2155', () {
    final tx = cib.parse(sampleBankMessages[0]);
    expect(tx, isNotNull);
    expect(tx!.availableBalance, 4997.46);
    expect(tx.cardOrAccount, '2155');
    expect(tx.balanceCurrency, 'EGP');
  });

  test('CIB IPN transfer has null balance', () {
    final tx = cib.parse(_msg2);
    expect(tx, isNotNull);
    expect(tx!.availableBalance, isNull);
    expect(tx.cardOrAccount, '5183');
  });

  test('Arabic debit extracts balance 9861.13 and card 6956', () {
    final tx = arabic.parse(sampleBankMessages[5]);
    expect(tx, isNotNull);
    expect(tx!.availableBalance, closeTo(9861.13, 0.01));
    expect(tx.cardOrAccount, '6956');
    expect(tx.balanceCurrency, 'EGP');
  });

  test('Arabic credit has null balance', () {
    final tx = arabic.parse(_msg7);
    expect(tx, isNotNull);
    expect(tx!.availableBalance, isNull);
  });

  group('BalanceService', () {
    late Database db;
    late BalanceService service;

    setUp(() async {
      db = await _openTestDb();
      service = BalanceService(db: DatabaseHelper.test(db));
    });

    tearDown(() async {
      await db.close();
    });

    test('returns latest balance per card', () async {
      await db.insert('transactions', _balanceTx(
        id: 'tx-1',
        balance: 5000,
        card: '2155',
        timestampMs: 1,
      ).toMap());
      await db.insert('transactions', _balanceTx(
        id: 'tx-2',
        balance: 4500,
        card: '2155',
        timestampMs: 2,
      ).toMap());
      await db.insert('transactions', _balanceTx(
        id: 'tx-3',
        balance: 4200,
        card: '2155',
        timestampMs: 3,
      ).toMap());

      final balances = await service.getCurrentBalances();
      expect(balances['CIB Bank ••2155'], 4200);
    });

    test('ignores null balances when computing current', () async {
      await db.insert('transactions', _balanceTx(
        id: 'tx-1',
        balance: 5000,
        card: '2155',
        timestampMs: 1,
      ).toMap());
      await db.insert('transactions', _balanceTx(
        id: 'tx-2',
        balance: null,
        card: '2155',
        timestampMs: 2,
        includeBalance: false,
      ).toMap());

      final balances = await service.getCurrentBalances();
      expect(balances['CIB Bank ••2155'], 5000);
    });

    test('balance history returns correct chronological points', () async {
      await db.insert('transactions', _balanceTx(
        id: 'tx-1',
        balance: 5000,
        card: '2155',
        timestampMs: 1000,
      ).toMap());
      await db.insert('transactions', _balanceTx(
        id: 'tx-2',
        balance: 4500,
        card: '2155',
        timestampMs: 2000,
      ).toMap());
      await db.insert('transactions', _balanceTx(
        id: 'tx-3',
        balance: 4200,
        card: '2155',
        timestampMs: 3000,
      ).toMap());

      final history = await service.getBalanceHistory(cardOrAccount: '2155');
      expect(history.length, 3);
      expect(history.map((p) => p.balance).toList(), [5000.0, 4500.0, 4200.0]);
      expect(
        history.first.timestamp.isBefore(history.last.timestamp),
        isTrue,
      );
    });
  });
}

import 'package:bank_sms_analytics/db/database_helper.dart';
import 'package:bank_sms_analytics/models/transaction.dart';
import 'package:bank_sms_analytics/services/balance_service.dart';
import 'package:bank_sms_analytics/services/monthly_analytics_service.dart';
import 'package:bank_sms_analytics/services/sms_service.dart';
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
        CREATE TABLE sync_metadata (
          id INTEGER PRIMARY KEY CHECK (id = 1),
          last_sync_timestamp INTEGER,
          total_transactions INTEGER,
          first_sync_completed INTEGER NOT NULL DEFAULT 0,
          deepest_sync_timestamp INTEGER NOT NULL DEFAULT 0
        )
      ''');
      await db.insert('sync_metadata', {
        'id': 1,
        'last_sync_timestamp': null,
        'total_transactions': 0,
        'first_sync_completed': 0,
        'deepest_sync_timestamp': 0,
      });
      await db.execute(
        'CREATE INDEX idx_transactions_tx_date ON transactions(COALESCE(timestamp, sms_date))',
      );
    },
  );
}

BankTransaction _tx({
  required String id,
  required DateTime when,
  required double amount,
  bool expense = true,
  String category = 'Food',
  String merchant = 'Shop',
  double? balance,
}) {
  return BankTransaction(
    id: id,
    smsHash: 'hash-$id',
    bank: 'CIB',
    bankName: 'CIB',
    type: expense ? TransactionType.debit : TransactionType.credit,
    amount: amount,
    currency: 'EGP',
    merchant: merchant,
    category: category,
    cardLast4: '1234',
    cardOrAccount: '1234',
    rawMessage: 'msg $id',
    isExpense: expense,
    timestamp: when,
    smsDate: when.millisecondsSinceEpoch,
    parsedAt: when,
    availableBalance: balance,
    balanceAfter: balance,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Deep sync helpers', () {
    test('Deep sync queries 365 days back', () {
      final now = DateTime(2026, 7, 8).millisecondsSinceEpoch;
      final floor = deepSyncDateFloorMs(
        nowMs: now,
        lookbackDays: SmsService.syncLookbackDays,
      );
      final oldMs = DateTime(2025, 8, 1).millisecondsSinceEpoch;
      expect(oldMs >= floor, isTrue);

      final tooOld = DateTime(2024, 1, 1).millisecondsSinceEpoch;
      expect(
        shouldIncludeInDeepSync(
          dateMs: tooOld,
          lookbackFloorMs: floor,
          deepestSyncTimestamp: null,
          isDeepResume: false,
        ),
        isFalse,
      );
    });

    test('Deep sync batches in chunks of 100', () {
      expect(deepSyncBatchCount(0), 0);
      expect(deepSyncBatchCount(1), 1);
      expect(deepSyncBatchCount(100), 1);
      expect(deepSyncBatchCount(101), 2);
      expect(deepSyncBatchCount(400), 4);
    });
  });

  group('Monthly analytics', () {
    late Database db;
    late DatabaseHelper helper;
    late TransactionRepository repository;
    late MonthlyAnalyticsService analytics;

    setUp(() async {
      db = await _openTestDb();
      helper = DatabaseHelper.test(db);
      repository = TransactionRepository(db: helper);
      analytics = MonthlyAnalyticsService(
        db: helper,
        repository: repository,
        balanceService: BalanceService(db: helper),
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('MonthlySummary aggregates debits and credits correctly', () async {
      await repository.insertTransaction(
        _tx(id: '1', when: DateTime(2026, 6, 5), amount: 100),
      );
      await repository.insertTransaction(
        _tx(id: '2', when: DateTime(2026, 6, 10), amount: 50),
      );
      await repository.insertTransaction(
        _tx(
          id: '3',
          when: DateTime(2026, 7, 3),
          amount: 200,
          expense: false,
        ),
      );
      await repository.insertTransaction(
        _tx(id: '4', when: DateTime(2026, 7, 4), amount: 120),
      );

      final june = await analytics.getMonthSummary(2026, 6);
      final july = await analytics.getMonthSummary(2026, 7);

      expect(june.totalSpent, 150);
      expect(june.totalIncome, 0);
      expect(june.transactionCount, 2);

      expect(july.totalSpent, 120);
      expect(july.totalIncome, 200);
      expect(july.netSavings, 80);
    });

    test('Month comparison calculates percentage change', () async {
      await repository.insertTransaction(
        _tx(id: 'j1', when: DateTime(2026, 6, 1), amount: 1000),
      );
      await repository.insertTransaction(
        _tx(id: 'j2', when: DateTime(2026, 7, 1), amount: 1200),
      );

      final cmp = await analytics.compareMonths(2026, 6, 2026, 7);
      expect(cmp.spentChangePercent, closeTo(20, 0.01));
    });

    test('Category breakdown groups by category', () async {
      await repository.insertTransaction(
        _tx(id: 'f1', when: DateTime(2026, 7, 1), amount: 100, category: 'Food'),
      );
      await repository.insertTransaction(
        _tx(id: 'f2', when: DateTime(2026, 7, 2), amount: 100, category: 'Food'),
      );
      await repository.insertTransaction(
        _tx(
          id: 't1',
          when: DateTime(2026, 7, 3),
          amount: 100,
          category: 'Transport',
        ),
      );

      final summary = await analytics.getMonthSummary(2026, 7);
      final food = summary.categoryBreakdown['Food'] ?? 0;
      final total = summary.totalSpent;
      expect(food / total, closeTo(0.666, 0.01));
    });

    test('Opening balance is first balance of month', () async {
      await repository.insertTransaction(
        _tx(
          id: 'b1',
          when: DateTime(2026, 7, 1, 10),
          amount: 50,
          balance: 5000,
        ),
      );
      await repository.insertTransaction(
        _tx(
          id: 'b2',
          when: DateTime(2026, 7, 2, 10),
          amount: 30,
          balance: 4970,
        ),
      );
      await repository.insertTransaction(
        _tx(
          id: 'b3',
          when: DateTime(2026, 7, 3, 10),
          amount: 20,
          balance: 4950,
        ),
      );

      final summary = await analytics.getMonthSummary(2026, 7);
      expect(summary.openingBalance, 5000);
      expect(summary.closingBalance, 4950);
    });

    test('Available months returns only months with data', () async {
      final empty = await analytics.getAvailableMonths();
      expect(empty, isEmpty);

      await repository.insertTransaction(
        _tx(id: 'm1', when: DateTime.utc(2026, 5, 15, 12), amount: 10),
      );
      final months = await analytics.getAvailableMonths();
      expect(months.length, 1);
      expect(months.first.year, 2026);
      expect(months.first.month, 5);
    });
  });
}

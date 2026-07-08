import 'package:bank_sms_analytics/db/daily_limit_repository.dart';
import 'package:bank_sms_analytics/db/database_helper.dart';
import 'package:bank_sms_analytics/models/transaction.dart';
import 'package:bank_sms_analytics/services/daily_limit_service.dart';
import 'package:bank_sms_analytics/services/sync_preferences.dart';
import 'package:bank_sms_analytics/services/transaction_repository.dart';
import 'package:bank_sms_analytics/utils/spending_period.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Database> _openTestDb() async {
  return openDatabase(
    inMemoryDatabasePath,
    singleInstance: false,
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
        CREATE TABLE daily_limits (
          date TEXT PRIMARY KEY,
          base_limit REAL NOT NULL,
          carried_over REAL NOT NULL DEFAULT 0,
          effective_limit REAL NOT NULL,
          spent REAL NOT NULL DEFAULT 0,
          remaining REAL NOT NULL,
          was_notified INTEGER NOT NULL DEFAULT 0
        )
      ''');
    },
  );
}

BankTransaction _expense(String id, double amount, DateTime when) {
  return BankTransaction(
    id: id,
    smsHash: id,
    bank: 'CIB',
    bankName: 'CIB',
    type: TransactionType.debit,
    amount: amount,
    currency: 'EGP',
    rawMessage: 'test',
    isExpense: true,
    parsedAt: when,
    timestamp: when,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late DatabaseHelper helper;
  late TransactionRepository txRepo;
  late SyncPreferences prefs;
  late DailyLimitService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = await _openTestDb();
    helper = DatabaseHelper.test(db);
    prefs = SyncPreferences();
    txRepo = TransactionRepository(db: helper);
    service = DailyLimitService(
      repository: DailyLimitRepository(db: helper),
      transactionRepository: txRepo,
      prefs: prefs,
    );
    await service.setMonthlyIncome(
      amount: 9000,
      resetDay: 5,
      setAt: DateTime(2026, 1, 1),
    );
  });

  test('Base limit for 9000 in 31-day period = 290.32', () async {
    final period = SpendingPeriod.forDate(DateTime(2026, 7, 10), 5);
    expect(period.daysInPeriod, 31);
    final base = 9000 / period.daysInPeriod;
    expect(base, closeTo(290.32, 0.01));
  });

  test('Reset day carries no carryover from previous period', () async {
    final resetDay = DateTime(2026, 7, 5);
    await db.insert('transactions', _expense('a', 500, resetDay).toMap());

    final limit = await service.getTodayLimit(forDate: resetDay);
    expect(limit.carriedOver, 0);
    expect(limit.baseLimit, closeTo(9000 / 31, 0.01));
  });

  test('Non-reset day carries yesterday surplus', () async {
    final day6 = DateTime(2026, 7, 6);
    final day7 = DateTime(2026, 7, 7);
    final base = 9000 / 31;
    await db.insert('transactions', _expense('b', 100, day6).toMap());

    final jul6 = await service.getTodayLimit(forDate: day6);
    expect(jul6.spent, 100);
    expect(jul6.remaining, closeTo(jul6.effectiveLimit - 100, 0.01));

    final jul7 = await service.getTodayLimit(forDate: day7);
    expect(jul7.carriedOver, closeTo(jul6.remaining, 0.01));
    expect(jul7.effectiveLimit, closeTo(base + jul6.remaining, 0.01));
  });

  test('Non-reset day carries yesterday deficit', () async {
    final day5 = DateTime(2026, 7, 5);
    final day6 = DateTime(2026, 7, 6);
    final base = 9000 / 31;
    await db.insert('transactions', _expense('c', 400, day5).toMap());

    final jul5 = await service.getTodayLimit(forDate: day5);
    final jul6 = await service.getTodayLimit(forDate: day6);
    expect(jul5.remaining, lessThan(0));
    expect(jul6.carriedOver, closeTo(jul5.remaining, 0.01));
    expect(jul6.effectiveLimit, closeTo(base + jul5.remaining, 0.01));
  });

  test('No notification path when income not set', () async {
    SharedPreferences.setMockInitialValues({});
    final emptyService = DailyLimitService(
      repository: DailyLimitRepository(db: helper),
      transactionRepository: txRepo,
      prefs: SyncPreferences(),
    );
    final limit = await emptyService.recalculateToday();
    expect(limit.effectiveLimit, 0);
    expect(limit.wasNotified, isFalse);
  });

  test('Overspend marks notification preference', () async {
    final today = DateTime(2026, 7, 5);
    await db.insert('transactions', _expense('d', 500, today).toMap());

    final limit = await service.recalculateToday(forDate: today);
    expect(limit.isOverspent, isTrue);
    expect(await prefs.wasDailyLimitOverspendNotified(today), isTrue);
  });

  test('Income set mid-period ignores prior days for carryover', () async {
    await db.insert('transactions', _expense('old1', 800, DateTime(2026, 7, 6)).toMap());
    await db.insert('transactions', _expense('old2', 800, DateTime(2026, 7, 7)).toMap());

    await service.setMonthlyIncome(amount: 4997, resetDay: 6);

    final today = await service.getTodayLimit(forDate: DateTime(2026, 7, 8));
    final base = 4997 / 31;
    expect(today.carriedOver, 0);
    expect(today.baseLimit, closeTo(base, 0.01));
    expect(today.spent, 0);
    expect(today.remaining, closeTo(base, 0.01));
  });

  test('Rebalance recalculates base from remaining income and days', () async {
    await service.setMonthlyIncome(
      amount: 9000,
      resetDay: 1,
      setAt: DateTime(2026, 6, 1),
    );

    final day1 = DateTime(2026, 6, 1);
    final day2 = DateTime(2026, 6, 2);
    final day3 = DateTime(2026, 6, 3);
    final day4 = DateTime(2026, 6, 4);
    await db.insert('transactions', _expense('r1', 800, day1).toMap());
    await db.insert('transactions', _expense('r2', 600, day2).toMap());
    await db.insert('transactions', _expense('r3', 600, day3).toMap());

    final preview = await service.previewRebalance(forDate: day4);
    expect(preview, isNotNull);
    expect(preview!.spentInPeriod, 2000);
    expect(preview.remainingBudget, 7000);
    expect(preview.daysRemaining, 27);
    expect(preview.newBase, closeTo(7000 / 27, 0.01));

    final rebalanced = await service.rebalanceDailyBase(forDate: day4);
    expect(rebalanced, isNotNull);
    expect(rebalanced!.baseLimit, closeTo(7000 / 27, 0.01));
    expect(rebalanced.carriedOver, 0);

    final day5 = await service.getTodayLimit(forDate: DateTime(2026, 6, 5));
    expect(day5.baseLimit, closeTo(7000 / 27, 0.01));
    expect(day5.carriedOver, closeTo(rebalanced.remaining, 0.01));
  });
}

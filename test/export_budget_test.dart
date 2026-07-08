import 'dart:convert';
import 'dart:io';

import 'package:bank_sms_analytics/db/budget_repository.dart';
import 'package:bank_sms_analytics/db/database_helper.dart';
import 'package:bank_sms_analytics/models/budget.dart';
import 'package:bank_sms_analytics/models/transaction.dart';
import 'package:bank_sms_analytics/services/budget_service.dart';
import 'package:bank_sms_analytics/services/export_service.dart';
import 'package:bank_sms_analytics/services/sync_preferences.dart';
import 'package:bank_sms_analytics/services/transaction_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
        CREATE TABLE budgets (
          id TEXT PRIMARY KEY,
          category TEXT NOT NULL UNIQUE,
          monthly_limit REAL NOT NULL,
          currency TEXT NOT NULL DEFAULT 'EGP',
          is_active INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER,
          rollover_enabled INTEGER NOT NULL DEFAULT 0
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
  required double amount,
  String category = 'Food',
  String merchant = 'Talabat',
  DateTime? when,
}) {
  final at = when ?? DateTime.now();
  return BankTransaction(
    id: id,
    smsHash: id,
    bank: 'cib',
    bankName: 'CIB Bank',
    type: TransactionType.debit,
    amount: amount,
    currency: 'EGP',
    merchant: merchant,
    category: category,
    rawMessage: 'test $id',
    isExpense: true,
    parsedAt: at,
    timestamp: at,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late DatabaseHelper helper;
  late TransactionRepository repository;
  late BudgetRepository budgetRepository;
  late ExportService exportService;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
  });

  setUp(() async {
    db = await _openTestDb();
    helper = DatabaseHelper.test(db);
    repository = TransactionRepository(db: helper);
    budgetRepository = BudgetRepository(db: helper);
    exportService = ExportService(repository: repository);
    exportService.setTestOutputDir(Directory.systemTemp.createTempSync('export_test'));
  });

  tearDown(() async {
    await db.close();
  });

  test('Export CSV contains correct columns and row count', () async {
    await repository.insertTransaction(_tx(id: 't1', amount: 100));
    await repository.insertTransaction(_tx(id: 't2', amount: 200, merchant: 'Uber'));
    await repository.insertTransaction(_tx(id: 't3', amount: 50, category: 'Transport', merchant: 'Uber'));

    final result = await exportService.exportTransactions(format: ExportFormat.csv);
    final lines = await File(result.path).readAsLines();
    expect(lines.first, contains('Date,Time,Bank,Card,Merchant'));
    expect(lines.length, 4);
  });

  test('Export JSON includes all transaction fields', () async {
    await repository.insertTransaction(_tx(id: 'json-1', amount: 42));
    final result = await exportService.exportTransactions(format: ExportFormat.json);
    final decoded = jsonDecode(await File(result.path).readAsString()) as List;
    expect(decoded.length, 1);
    expect(decoded.first['rawSms'], isNotNull);
    expect(decoded.first['raw_message'], isNotNull);
  });

  test('BudgetService calculates spent amount correctly for category', () async {
    await budgetRepository.upsertBudget(
      Budget(id: 'b1', category: BudgetCategories.food, monthlyLimit: 3000, isActive: true),
    );
    await repository.insertTransaction(_tx(id: 'f1', amount: 100));
    await repository.insertTransaction(_tx(id: 'f2', amount: 200));

    final service = BudgetService(
      budgetRepository: budgetRepository,
      transactionRepository: repository,
    );
    final status = await service.getCurrentMonthStatus();
    expect(status[BudgetCategories.food]!.spent, 300);
  });

  test('BudgetService returns 80% alert when threshold crossed', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = SyncPreferences();

    await budgetRepository.upsertBudget(
      Budget(id: 'b1', category: BudgetCategories.food, monthlyLimit: 1000, isActive: true),
    );
    await repository.insertTransaction(_tx(id: 'f1', amount: 850));

    final service = BudgetService(
      budgetRepository: budgetRepository,
      transactionRepository: repository,
      prefs: prefs,
    );

    final alerts = await service.checkBudgetAlerts();
    expect(alerts, contains(BudgetCategories.food));
  });

  test('BudgetService does not double-alert in same month', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = SyncPreferences();

    await budgetRepository.upsertBudget(
      Budget(id: 'b1', category: BudgetCategories.food, monthlyLimit: 1000, isActive: true),
    );
    await repository.insertTransaction(_tx(id: 'f1', amount: 850));

    final service = BudgetService(
      budgetRepository: budgetRepository,
      transactionRepository: repository,
      prefs: prefs,
    );

    final first = await service.checkBudgetAlerts();
    final second = await service.checkBudgetAlerts();
    expect(first, isNotEmpty);
    expect(second, isEmpty);
  });

  test('Category override updates transaction category', () async {
    await repository.insertTransaction(_tx(id: 'cat-1', amount: 100, merchant: 'Talabat'));
    await repository.setCategory('cat-1', BudgetCategories.shopping);
    final rows = await repository.getAll();
    expect(rows.first.category, BudgetCategories.shopping);
  });

  test('TodaySummary calculates spent amount for today only', () async {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    await repository.insertTransaction(
      _tx(id: 'today-1', amount: 150, when: todayStart.add(const Duration(hours: 10))),
    );
    await repository.insertTransaction(
      _tx(id: 'today-2', amount: 50, when: todayStart.add(const Duration(hours: 14))),
    );
    await repository.insertTransaction(
      _tx(id: 'yesterday-1', amount: 999, when: todayStart.subtract(const Duration(hours: 2))),
    );

    final summary = await repository.todaySummary();
    expect(summary.spentToday, 200);
    expect(summary.transactionCount, 2);
    expect(summary.spentYesterday, closeTo(999, 0.01));
  });
}

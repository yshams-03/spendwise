import 'package:sqflite_sqlcipher/sqflite.dart';

import '../db/database_helper.dart';
import '../models/budget.dart';
import '../models/transaction.dart';
import '../parsers/merchant_normalizer.dart';
import 'category_service.dart';

class TransactionRepository {
  TransactionRepository({DatabaseHelper? db, CategoryService? categoryService})
      : _db = db ?? DatabaseHelper.instance,
        _categories = categoryService ?? CategoryService(db: db);

  final DatabaseHelper _db;
  final CategoryService _categories;

  // Session cache for charts.
  Map<String, double>? _categoryCache;
  List<DailySpend>? _dailyCache;
  DateTime? _cacheTime;
  static const _cacheTtl = Duration(minutes: 5);

  void invalidateCache() {
    _categoryCache = null;
    _dailyCache = null;
    _cacheTime = null;
  }

  bool get _cacheValid {
    if (_cacheTime == null) return false;
    return DateTime.now().difference(_cacheTime!) < _cacheTtl;
  }

  Future<int> saveAll(List<BankTransaction> items) async {
    invalidateCache();
    final enriched = await applyLearnedCategories(items);
    return _db.upsertAll(enriched);
  }

  Future<int> insertTransactionsBatch(List<BankTransaction> items) async {
    if (items.isEmpty) return 0;
    invalidateCache();
    final enriched = await applyLearnedCategories(items);
    final db = await _db.database;
    var inserted = 0;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final tx in enriched) {
        if (tx.type == TransactionType.systemNotice) continue;
        batch.insert(
          'transactions',
          tx.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      final results = await batch.commit(noResult: false);
      for (final r in results) {
        if (r is int && r != -1) inserted++;
      }
    });
    return inserted;
  }

  /// Applies user-learned merchant → category mappings to parsed SMS rows.
  Future<List<BankTransaction>> applyLearnedCategories(
    List<BankTransaction> items,
  ) async {
    if (items.isEmpty) return items;
    final userCategories = await _db.getAllUserMerchantCategories();
    if (userCategories.isEmpty) return items;

    return [
      for (final tx in items)
        if (tx.category == null || tx.category!.isEmpty)
          () {
            final key = merchantCategoryKey(tx.merchant ?? tx.counterparty);
            final learned = key == null ? null : userCategories[key];
            return learned == null ? tx : tx.copyWith(category: learned);
          }()
        else
          tx,
    ];
  }

  Future<bool> insertTransaction(BankTransaction tx) async {
    if (tx.type == TransactionType.systemNotice) return false;
    invalidateCache();
    try {
      final db = await _db.database;
      final result = await db.insert(
        'transactions',
        tx.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      return result != -1;
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) return false;
      rethrow;
    }
  }

  Future<List<BankTransaction>> getExpenses() =>
      _db.getAll(expensesOnly: true);

  Future<List<BankTransaction>> getExpensesInRange({
    DateTime? from,
    DateTime? to,
  }) =>
      _db.getAll(expensesOnly: true, from: from, to: to);

  Future<List<BankTransaction>> getAll({
    int? limit,
    int? offset,
    String? search,
    String? bankFilter,
    String? categoryFilter,
    DateTime? from,
    DateTime? to,
  }) =>
      _db.getAll(
        limit: limit,
        offset: offset,
        search: search,
        bankFilter: bankFilter,
        categoryFilter: categoryFilter,
        from: from,
        to: to,
      );

  Future<int> countAll() => _db.countAll();

  Future<(DateTime? earliest, DateTime? latest)> getTransactionDateBounds() =>
      _db.getTransactionDateBounds();

  Future<void> setCategory(String transactionId, String category) async {
    final tx = await _db.getTransactionById(transactionId);
    await _db.setCategoryOverride(transactionId, category);
    final merchantKey = merchantCategoryKey(tx?.merchant ?? tx?.counterparty);
    if (merchantKey != null) {
      await _db.upsertUserMerchantCategory(merchantKey, category);
      _categories.invalidateCache();
    }
    invalidateCache();
  }

  Future<void> setNote(String transactionId, String? note) async {
    await _db.setTransactionNote(transactionId, note);
    invalidateCache();
  }

  Future<double> monthToDateTotal() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month);
    return _db.totalExpenses(from: start, to: now);
  }

  Future<double> monthToDateIncome() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month);
    return _db.totalIncome(from: start, to: now);
  }

  Future<double> lastMonthTotal() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month - 1);
    final end = DateTime(now.year, now.month, 0, 23, 59, 59);
    return _db.totalExpenses(from: start, to: end);
  }

  static (DateTime start, DateTime end) dayRange(DateTime day) {
    final start = DateTime(day.year, day.month, day.day);
    final end = DateTime(day.year, day.month, day.day, 23, 59, 59, 999);
    return (start, end);
  }

  Future<double> getDailySpent(DateTime day) async {
    final (start, end) = dayRange(day);
    return _db.totalExpenses(from: start, to: end);
  }

  Future<double> getPeriodSpent(DateTime periodStart, DateTime throughDay) async {
    final (start, _) = dayRange(periodStart);
    final (_, end) = dayRange(throughDay);
    return _db.totalExpenses(from: start, to: end);
  }

  Future<TodaySummary> todaySummary() async {
    final now = DateTime.now();
    final (todayStart, todayEnd) = dayRange(now);
    final yesterday = now.subtract(const Duration(days: 1));
    final (yesterdayStart, yesterdayEnd) = dayRange(yesterday);

    final spentToday = await _db.totalExpenses(from: todayStart, to: todayEnd);
    final spentYesterday =
        await _db.totalExpenses(from: yesterdayStart, to: yesterdayEnd);
    final todayTxs = await _db.getAll(
      expensesOnly: true,
      from: todayStart,
      to: todayEnd,
    );

    return TodaySummary(
      spentToday: spentToday,
      transactionCount: todayTxs.length,
      spentYesterday: spentYesterday,
    );
  }

  Future<MonthSummary> currentMonthSummary() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month);
    final spent = await _db.totalExpenses(from: start, to: now);
    final income = await _db.totalIncome(from: start, to: now);
    final all = await _db.getAll(from: start, to: now);
    return MonthSummary(
      totalSpent: spent,
      totalIncome: income,
      netSavings: income - spent,
      transactionCount: all.length,
      lastMonthSpent: await lastMonthTotal(),
    );
  }

  Future<Map<String, double>> merchantTotals() => _db.expensesByMerchant();

  Future<Map<String, double>> categoryTotals() async {
    if (_cacheValid && _categoryCache != null) return _categoryCache!;
    final fromDb = await _db.expensesByCategory();
    if (fromDb.isNotEmpty) {
      _categoryCache = fromDb;
      _cacheTime = DateTime.now();
      return fromDb;
    }
    final expenses = await getExpenses();
    final totals = <String, double>{};
    for (final tx in expenses) {
      final category = _categories.getCategoryForTransaction(tx);
      totals[category] = (totals[category] ?? 0) + tx.amount;
    }
    _categoryCache = totals;
    _cacheTime = DateTime.now();
    return totals;
  }

  Future<List<DailySpend>> dailySpendLastDays(int days) async {
    if (_cacheValid && _dailyCache != null && _dailyCache!.length == days) {
      return _dailyCache!;
    }
    final expenses = await getExpenses();
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: days - 1));

    final buckets = <DateTime, double>{};
    for (var i = 0; i < days; i++) {
      final day = start.add(Duration(days: i));
      buckets[DateTime(day.year, day.month, day.day)] = 0;
    }

    for (final tx in expenses) {
      final when = tx.timestamp ??
          (tx.smsDate == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(tx.smsDate!));
      if (when == null || when.isBefore(start)) continue;
      final key = DateTime(when.year, when.month, when.day);
      if (buckets.containsKey(key)) {
        buckets[key] = (buckets[key] ?? 0) + tx.amount;
      }
    }

    final result = buckets.entries
        .map((e) => DailySpend(date: e.key, amount: e.value))
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    _dailyCache = result;
    _cacheTime = DateTime.now();
    return result;
  }

  Future<List<Budget>> getBudgets() => _db.getBudgets();

  Future<void> setBudget(Budget budget) => _db.upsertBudget(budget);

  Future<double> categorySpendThisMonth(String category) async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month);
    final all = await _db.getAll(
      expensesOnly: true,
      from: start,
      to: now,
    );
    return all
        .where(
          (tx) => BudgetCategories.normalizeTransactionCategory(
                _categories.getCategoryForTransaction(tx),
              ) ==
              category,
        )
        .fold<double>(0.0, (sum, tx) => sum + tx.amount);
  }

  Future<void> clear() async {
    await _db.clearAll();
    invalidateCache();
  }
}

class DailySpend {
  const DailySpend({required this.date, required this.amount});

  final DateTime date;
  final double amount;
}

class TodaySummary {
  const TodaySummary({
    required this.spentToday,
    required this.transactionCount,
    required this.spentYesterday,
  });

  final double spentToday;
  final int transactionCount;
  final double spentYesterday;

  double? get percentChangeVsYesterday {
    if (spentYesterday == 0) return null;
    return ((spentToday - spentYesterday) / spentYesterday) * 100;
  }
}

class MonthSummary {
  const MonthSummary({
    required this.totalSpent,
    required this.totalIncome,
    required this.netSavings,
    required this.transactionCount,
    required this.lastMonthSpent,
  });

  final double totalSpent;
  final double totalIncome;
  final double netSavings;
  final int transactionCount;
  final double lastMonthSpent;

  double? get percentChangeVsLastMonth {
    if (lastMonthSpent == 0) return null;
    return ((totalSpent - lastMonthSpent) / lastMonthSpent) * 100;
  }
}

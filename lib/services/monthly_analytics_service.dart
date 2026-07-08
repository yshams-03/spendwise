import 'package:intl/intl.dart';

import '../db/database_helper.dart';
import '../models/balance_point.dart';
import '../models/monthly_summary.dart';
import '../models/transaction.dart';
import 'balance_service.dart';
import 'transaction_repository.dart';

/// Monthly analytics with in-memory session cache.
class MonthlyAnalyticsService {
  MonthlyAnalyticsService({
    DatabaseHelper? db,
    TransactionRepository? repository,
    BalanceService? balanceService,
  })  : _db = db ?? DatabaseHelper.instance,
        _repository = repository ?? TransactionRepository(),
        _balanceService = balanceService ?? BalanceService();

  final DatabaseHelper _db;
  final TransactionRepository _repository;
  final BalanceService _balanceService;

  final Map<String, MonthlySummary> _cache = {};

  void invalidateCache() => _cache.clear();

  static (DateTime start, DateTime end) monthRange(int year, int month) {
    final start = DateTime(year, month);
    final end = DateTime(year, month + 1).subtract(const Duration(seconds: 1));
    return (start, end);
  }

  Future<List<MonthlySummary>> getAvailableMonths({
    int limit = 12,
    int offset = 0,
  }) async {
    final months = await _db.distinctTransactionMonths(
      limit: limit,
      offset: offset,
    );
    final summaries = <MonthlySummary>[];
    for (final (year, month) in months) {
      summaries.add(await getMonthSummary(year, month));
    }
    return summaries;
  }

  Future<int> countAvailableMonths() => _db.countDistinctTransactionMonths();

  Future<MonthlySummary> getMonthSummary(int year, int month) async {
    final key = '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';
    final cached = _cache[key];
    if (cached != null) return cached;

    final (start, end) = monthRange(year, month);
    final spent = await _db.totalExpenses(from: start, to: end);
    final income = await _db.totalIncome(from: start, to: end);
    final txs = await _repository.getAll(from: start, to: end);
    final categories = await _db.expensesByCategory(from: start, to: end);
    final merchants = await _db.expensesByMerchant(from: start, to: end);
    final balances = await _monthBalances(start, end);

    final summary = MonthlySummary(
      year: year,
      month: month,
      totalSpent: spent,
      totalIncome: income,
      netSavings: income - spent,
      transactionCount: txs.length,
      categoryBreakdown: categories,
      topMerchants: Map.fromEntries(
        merchants.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value))
          ..take(10),
      ),
      openingBalance: balances.$1,
      closingBalance: balances.$2,
    );
    _cache[key] = summary;
    return summary;
  }

  Future<(double?, double?)> _monthBalances(DateTime start, DateTime end) async {
    final history = await _balanceService.getBalanceHistory();
    final inMonth = history
        .where((p) => !p.timestamp.isBefore(start) && !p.timestamp.isAfter(end))
        .toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    if (inMonth.isEmpty) return (null, null);
    return (inMonth.first.balance, inMonth.last.balance);
  }

  Future<MonthComparison> compareMonths(
    int year1,
    int month1,
    int year2,
    int month2,
  ) async {
    final previous = await getMonthSummary(year1, month1);
    final current = await getMonthSummary(year2, month2);
    return MonthComparison(
      spentChangePercent: _pctChange(previous.totalSpent, current.totalSpent),
      incomeChangePercent: _pctChange(previous.totalIncome, current.totalIncome),
      savingsChangePercent: _pctChange(previous.netSavings, current.netSavings),
      previous: previous,
      current: current,
    );
  }

  Future<MonthComparison?> compareWithPreviousMonth(int year, int month) async {
    final prev = DateTime(year, month - 1);
    return compareMonths(prev.year, prev.month, year, month);
  }

  Future<List<BankTransaction>> getMonthTransactions(
    int year,
    int month, {
    int? limit,
    int? offset,
  }) {
    final (start, end) = monthRange(year, month);
    return _repository.getAll(from: start, to: end, limit: limit, offset: offset);
  }

  Future<Map<DateTime, double>> dailySpendForMonth(int year, int month) async {
    final (start, end) = monthRange(year, month);
    final txs = await _repository.getExpensesInRange(from: start, to: end);
    final buckets = <DateTime, double>{};
    for (final tx in txs) {
      final when = _txDate(tx);
      final key = DateTime(when.year, when.month, when.day);
      buckets[key] = (buckets[key] ?? 0) + tx.amount;
    }
    return buckets;
  }

  Future<List<BalancePoint>> balanceTrendForMonth(int year, int month) async {
    final (start, end) = monthRange(year, month);
    return balanceTrendForRange(start, end);
  }

  Future<MonthlySummary> getDateRangeSummary(
    DateTime start,
    DateTime end, {
    String? label,
  }) async {
    final rangeStart = DateTime(start.year, start.month, start.day);
    final rangeEnd = DateTime(
      end.year,
      end.month,
      end.day,
      23,
      59,
      59,
      999,
    );
    final spent = await _db.totalExpenses(from: rangeStart, to: rangeEnd);
    final income = await _db.totalIncome(from: rangeStart, to: rangeEnd);
    final txs = await _repository.getAll(from: rangeStart, to: rangeEnd);
    final categories =
        await _db.expensesByCategory(from: rangeStart, to: rangeEnd);
    final merchants =
        await _db.expensesByMerchant(from: rangeStart, to: rangeEnd);
    final balances = await _monthBalances(rangeStart, rangeEnd);

    return MonthlySummary(
      year: rangeStart.year,
      month: rangeStart.month,
      totalSpent: spent,
      totalIncome: income,
      netSavings: income - spent,
      transactionCount: txs.length,
      categoryBreakdown: categories,
      topMerchants: Map.fromEntries(
        merchants.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value))
          ..take(10),
      ),
      openingBalance: balances.$1,
      closingBalance: balances.$2,
      label: label,
    );
  }

  Future<List<BalancePoint>> balanceTrendForRange(
    DateTime start,
    DateTime end,
  ) async {
    final history = await _balanceService.getBalanceHistory();
    return history
        .where((p) => !p.timestamp.isBefore(start) && !p.timestamp.isAfter(end))
        .toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
  }

  static String formatDateRangeLabel(DateTime start, DateTime end) {
    final fmt = DateFormat('MMM d, yyyy');
    final sameYear = start.year == end.year;
    final sameMonth = sameYear && start.month == end.month;
    if (sameMonth) {
      return '${DateFormat('MMM d').format(start)} – ${DateFormat('d, yyyy').format(end)}';
    }
    if (sameYear) {
      return '${DateFormat('MMM d').format(start)} – ${fmt.format(end)}';
    }
    return '${fmt.format(start)} – ${fmt.format(end)}';
  }

  static double? _pctChange(double from, double to) {
    if (from == 0) return null;
    return ((to - from) / from) * 100;
  }

  static DateTime _txDate(BankTransaction tx) {
    return tx.timestamp ??
        (tx.smsDate != null
            ? DateTime.fromMillisecondsSinceEpoch(tx.smsDate!)
            : tx.parsedAt);
  }
}

/// Pure helpers for sync date filtering (unit tested).
int deepSyncDateFloorMs({
  required int nowMs,
  required int lookbackDays,
  int? deepestSyncTimestamp,
}) {
  final oneYearAgo = nowMs - Duration(days: lookbackDays).inMilliseconds;
  if (deepestSyncTimestamp != null &&
      deepestSyncTimestamp > 0 &&
      deepestSyncTimestamp > oneYearAgo) {
    return oneYearAgo;
  }
  return oneYearAgo;
}

/// Whether a bank SMS falls within the sync lookback window.
bool shouldIncludeInDeepSync({
  required int dateMs,
  required int lookbackFloorMs,
  int? deepestSyncTimestamp,
  bool isDeepResume = false,
}) {
  return dateMs >= lookbackFloorMs;
}

int deepSyncBatchCount(int totalMessages, {int batchSize = 100}) {
  if (totalMessages <= 0) return 0;
  return (totalMessages + batchSize - 1) ~/ batchSize;
}

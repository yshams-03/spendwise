import '../db/daily_limit_repository.dart';
import '../models/daily_limit.dart';
import '../models/monthly_income.dart';
import '../models/period_rebudget.dart';
import '../utils/spending_period.dart';
import 'notification_service.dart';
import 'sync_preferences.dart';
import 'transaction_repository.dart';

class DailyLimitService {
  DailyLimitService({
    DailyLimitRepository? repository,
    TransactionRepository? transactionRepository,
    SyncPreferences? prefs,
    NotificationService? notifications,
  })  : _repo = repository ?? DailyLimitRepository(),
        _txRepo = transactionRepository ?? TransactionRepository(),
        _prefs = prefs ?? SyncPreferences(),
        _notifications = notifications ?? NotificationService.instance;

  final DailyLimitRepository _repo;
  final TransactionRepository _txRepo;
  final SyncPreferences _prefs;
  final NotificationService _notifications;

  Future<MonthlyIncome?> getMonthlyIncome() async {
    final amount = await _prefs.monthlyIncomeAmount();
    if (amount <= 0) return null;
    return MonthlyIncome(
      amount: amount,
      currency: await _prefs.monthlyIncomeCurrency(),
      resetDay: await _prefs.monthlyIncomeResetDay(),
      setAt: await _prefs.monthlyIncomeSetAt() ?? DateTime.now(),
    );
  }

  Future<SpendingPeriod?> getCurrentPeriod() async {
    final income = await getMonthlyIncome();
    if (income == null) return null;
    return SpendingPeriod.forDate(DateTime.now(), income.resetDay);
  }

  Future<PeriodRebudget?> getActiveRebudget(SpendingPeriod period) async {
    return _prefs.periodRebudgetFor(period.start);
  }

  Future<RebalancePreview?> previewRebalance({DateTime? forDate}) async {
    final income = await getMonthlyIncome();
    if (income == null || income.amount <= 0) return null;

    final today = _dateOnly(forDate ?? DateTime.now());
    final period = SpendingPeriod.forDate(today, income.resetDay);
    final spent = await _txRepo.getPeriodSpent(period.start, today);
    final daysRemaining = _daysRemainingInPeriod(period, today);
    if (daysRemaining <= 0) return null;

    final remaining = income.amount - spent;
    if (remaining <= 0) return null;

    return RebalancePreview(
      income: income.amount,
      spentInPeriod: spent,
      remainingBudget: remaining,
      daysRemaining: daysRemaining,
      currentBase: income.amount / period.daysInPeriod,
      newBase: remaining / daysRemaining,
    );
  }

  /// Recalculate daily base: (income − spent this period) ÷ days remaining.
  Future<DailyLimit?> rebalanceDailyBase({DateTime? forDate}) async {
    final today = _dateOnly(forDate ?? DateTime.now());
    final preview = await previewRebalance(forDate: today);
    if (preview == null) return null;

    final income = await getMonthlyIncome();
    if (income == null) return null;

    final period = SpendingPeriod.forDate(today, income.resetDay);
    await _prefs.setPeriodRebudget(
      periodStart: period.start,
      rebalanceDate: today,
      newBaseLimit: preview.newBase,
    );
    await _repo.clearBetween(today, period.end);
    return recalculateToday(forDate: today);
  }

  Future<DailyLimit> getTodayLimit({DateTime? forDate}) async {
    final income = await getMonthlyIncome();
    if (income == null || income.amount <= 0) {
      return _emptyLimit(_dateOnly(forDate ?? DateTime.now()));
    }

    final period = SpendingPeriod.forDate(
      _dateOnly(forDate ?? DateTime.now()),
      income.resetDay,
    );
    final limits = await _computePeriodLimits(
      period: period,
      income: income,
      through: _dateOnly(forDate ?? DateTime.now()),
    );
    if (limits.isEmpty) {
      return _emptyLimit(_dateOnly(forDate ?? DateTime.now()));
    }
    return limits.last;
  }

  Future<DailyLimit> recalculateToday({DateTime? forDate}) async {
    final today = _dateOnly(forDate ?? DateTime.now());
    final income = await getMonthlyIncome();
    final limit = await getTodayLimit(forDate: today);

    if (income == null || income.amount <= 0) {
      return limit;
    }

    if (limit.isOverspent) {
      final already = await _prefs.wasDailyLimitOverspendNotified(today);
      if (!already) {
        await _notifications.showDailyLimitOverspend(
          spent: limit.spent,
          limit: limit.effectiveLimit,
        );
        await _prefs.markDailyLimitOverspendNotified(today);
        await _repo.upsert(limit.copyWith(wasNotified: true));
      }
    }

    return limit;
  }

  Future<void> setMonthlyIncome({
    required double amount,
    String currency = 'EGP',
    required int resetDay,
    DateTime? setAt,
  }) async {
    await _prefs.setMonthlyIncome(
      amount: amount,
      currency: currency,
      resetDay: resetDay,
      setAt: setAt,
    );
    final period = SpendingPeriod.forDate(DateTime.now(), resetDay);
    await _repo.clearBetween(period.start, period.end);
  }

  Future<List<DailyLimit>> getPeriodLimits(SpendingPeriod period) async {
    final income = await getMonthlyIncome();
    if (income == null) return [];
    return _computePeriodLimits(
      period: period,
      income: income,
      through: period.end,
    );
  }

  Future<List<DailyLimit>> _computePeriodLimits({
    required SpendingPeriod period,
    required MonthlyIncome income,
    required DateTime through,
  }) async {
    final defaultBase = income.amount / period.daysInPeriod;
    final resetDay = income.resetDay;
    final rebudget = await _prefs.periodRebudgetFor(period.start);
    final limits = <DailyLimit>[];
    double? prevRemaining;

    final incomeSetDate = _dateOnly(income.setAt);
    final effectiveStart = incomeSetDate.isBefore(period.start)
        ? period.start
        : incomeSetDate;

    for (final day in period.days) {
      if (day.isBefore(effectiveStart)) continue;
      if (day.isAfter(through)) break;

      final usesRebudget = rebudget != null && !day.isBefore(rebudget.rebalanceDate);
      final baseLimit = usesRebudget ? rebudget.newBaseLimit : defaultBase;

      final isFirstTrackingDay = _isSameDay(day, effectiveStart);
      final isResetDay = SpendingPeriod.isResetDay(day, resetDay);
      final isRebalanceDay =
          rebudget != null && _isSameDay(day, rebudget.rebalanceDate);
      final carriedOver = (!isResetDay &&
              !isFirstTrackingDay &&
              !isRebalanceDay &&
              prevRemaining != null)
          ? prevRemaining!
          : 0.0;
      final effectiveLimit = baseLimit + carriedOver;
      final spent = await _txRepo.getDailySpent(day);
      final existing = await _repo.getByDate(day);

      final limit = DailyLimit(
        date: day,
        baseLimit: baseLimit,
        carriedOver: carriedOver,
        effectiveLimit: effectiveLimit,
        spent: spent,
        remaining: effectiveLimit - spent,
        wasNotified: existing?.wasNotified ?? false,
      );

      await _repo.upsert(limit);
      limits.add(limit);
      prevRemaining = limit.remaining;
    }

    return limits;
  }

  static int _daysRemainingInPeriod(SpendingPeriod period, DateTime fromDay) {
    final start = DateTime(fromDay.year, fromDay.month, fromDay.day);
    final end = DateTime(period.end.year, period.end.month, period.end.day);
    return end.difference(start).inDays + 1;
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  DailyLimit _emptyLimit(DateTime today) => DailyLimit(
        date: _dateOnly(today),
        baseLimit: 0,
        carriedOver: 0,
        effectiveLimit: 0,
        spent: 0,
        remaining: 0,
        wasNotified: false,
      );

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
}

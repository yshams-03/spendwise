import 'package:shared_preferences/shared_preferences.dart';

import '../models/period_rebudget.dart';

class SyncPreferences {
  SyncPreferences({SharedPreferences? prefs}) : _prefs = prefs;

  SharedPreferences? _prefs;

  static const _lastSyncKey = 'last_sms_sync_ms';
  static const _themeModeKey = 'theme_mode';
  static const _senderFiltersKey = 'sender_filters';
  static const _autoLockMinutesKey = 'auto_lock_minutes';
  static const _welcomeSyncDismissedKey = 'welcome_sync_dismissed';

  Future<SharedPreferences> get prefs async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<int?> lastSyncTimestamp() async {
    final p = await prefs;
    final v = p.getInt(_lastSyncKey);
    return v;
  }

  Future<void> setLastSyncTimestamp(int ms) async {
    final p = await prefs;
    await p.setInt(_lastSyncKey, ms);
  }

  Future<String?> themeMode() async {
    final p = await prefs;
    return p.getString(_themeModeKey);
  }

  Future<void> setThemeMode(String mode) async {
    final p = await prefs;
    await p.setString(_themeModeKey, mode);
  }

  Future<List<String>> senderFilters() async {
    final p = await prefs;
    return p.getStringList(_senderFiltersKey) ?? [];
  }

  Future<void> setSenderFilters(List<String> filters) async {
    final p = await prefs;
    await p.setStringList(_senderFiltersKey, filters);
  }

  /// Auto-lock duration in minutes. 0 = never.
  Future<int> autoLockMinutes() async {
    final p = await prefs;
    return p.getInt(_autoLockMinutesKey) ?? 2;
  }

  Future<void> setAutoLockMinutes(int minutes) async {
    final p = await prefs;
    await p.setInt(_autoLockMinutesKey, minutes);
  }

  Future<bool> welcomeSyncDismissed() async {
    final p = await prefs;
    return p.getBool(_welcomeSyncDismissedKey) ?? false;
  }

  Future<void> setWelcomeSyncDismissed(bool value) async {
    final p = await prefs;
    await p.setBool(_welcomeSyncDismissedKey, value);
  }

  static const _autoExportKey = 'auto_export_monthly';
  static const _budgetAlertsKey = 'budget_alerts_enabled';
  static const _dailySummaryKey = 'daily_summary_enabled';
  static const _budgetAlertPrefix = 'budget_alert_sent_';
  static const _monthlyIncomeAmountKey = 'monthly_income_amount';
  static const _monthlyIncomeCurrencyKey = 'monthly_income_currency';
  static const _monthlyIncomeResetDayKey = 'monthly_income_reset_day';
  static const _monthlyIncomeSetAtKey = 'monthly_income_set_at';
  static const _dailyLimitOverspendPrefix = 'daily_limit_overspend_';
  static const _rebudgetPeriodStartKey = 'daily_limit_rebudget_period_start';
  static const _rebudgetDateKey = 'daily_limit_rebudget_date';
  static const _rebudgetNewBaseKey = 'daily_limit_rebudget_new_base';

  Future<bool> autoExportMonthly() async {
    final p = await prefs;
    return p.getBool(_autoExportKey) ?? false;
  }

  Future<void> setAutoExportMonthly(bool value) async {
    final p = await prefs;
    await p.setBool(_autoExportKey, value);
  }

  Future<bool> budgetAlertsEnabled() async {
    final p = await prefs;
    return p.getBool(_budgetAlertsKey) ?? true;
  }

  Future<void> setBudgetAlertsEnabled(bool value) async {
    final p = await prefs;
    await p.setBool(_budgetAlertsKey, value);
  }

  Future<bool> dailySummaryEnabled() async {
    final p = await prefs;
    return p.getBool(_dailySummaryKey) ?? false;
  }

  Future<void> setDailySummaryEnabled(bool value) async {
    final p = await prefs;
    await p.setBool(_dailySummaryKey, value);
  }

  Future<bool> wasBudgetAlertSent(String key) async {
    final p = await prefs;
    return p.getBool('$_budgetAlertPrefix$key') ?? false;
  }

  Future<void> markBudgetAlertSent(String key) async {
    final p = await prefs;
    await p.setBool('$_budgetAlertPrefix$key', true);
  }

  Future<void> clearBudgetAlertFlagsForMonth(String monthKey) async {
    final p = await prefs;
    final keys = p.getKeys().where((k) => k.contains(monthKey));
    for (final key in keys) {
      await p.remove(key);
    }
  }

  Future<double> monthlyIncomeAmount() async {
    final p = await prefs;
    return p.getDouble(_monthlyIncomeAmountKey) ?? 0;
  }

  Future<String> monthlyIncomeCurrency() async {
    final p = await prefs;
    return p.getString(_monthlyIncomeCurrencyKey) ?? 'EGP';
  }

  Future<int> monthlyIncomeResetDay() async {
    final p = await prefs;
    return p.getInt(_monthlyIncomeResetDayKey) ?? 1;
  }

  Future<DateTime?> monthlyIncomeSetAt() async {
    final p = await prefs;
    final raw = p.getString(_monthlyIncomeSetAtKey);
    if (raw == null) return null;
    return DateTime.tryParse(raw);
  }

  Future<void> setMonthlyIncome({
    required double amount,
    String currency = 'EGP',
    required int resetDay,
    DateTime? setAt,
  }) async {
    final p = await prefs;
    await p.setDouble(_monthlyIncomeAmountKey, amount);
    await p.setString(_monthlyIncomeCurrencyKey, currency);
    await p.setInt(_monthlyIncomeResetDayKey, resetDay.clamp(1, 31));
    await p.setString(
      _monthlyIncomeSetAtKey,
      (setAt ?? DateTime.now()).toIso8601String(),
    );
    await clearPeriodRebudget();
  }

  Future<void> clearMonthlyIncome() async {
    final p = await prefs;
    await p.remove(_monthlyIncomeAmountKey);
    await p.remove(_monthlyIncomeCurrencyKey);
    await p.remove(_monthlyIncomeResetDayKey);
    await p.remove(_monthlyIncomeSetAtKey);
    await clearPeriodRebudget();
  }

  static String _periodKey(DateTime periodStart) =>
      '${periodStart.year}-${periodStart.month.toString().padLeft(2, '0')}-${periodStart.day.toString().padLeft(2, '0')}';

  Future<void> setPeriodRebudget({
    required DateTime periodStart,
    required DateTime rebalanceDate,
    required double newBaseLimit,
  }) async {
    final p = await prefs;
    await p.setString(_rebudgetPeriodStartKey, _periodKey(periodStart));
    await p.setString(_rebudgetDateKey, rebalanceDate.toIso8601String());
    await p.setDouble(_rebudgetNewBaseKey, newBaseLimit);
  }

  Future<PeriodRebudget?> periodRebudgetFor(DateTime periodStart) async {
    final p = await prefs;
    final storedStart = p.getString(_rebudgetPeriodStartKey);
    final rawDate = p.getString(_rebudgetDateKey);
    final newBase = p.getDouble(_rebudgetNewBaseKey);
    if (storedStart == null || rawDate == null || newBase == null) return null;
    if (storedStart != _periodKey(periodStart)) return null;
    final date = DateTime.tryParse(rawDate);
    if (date == null) return null;
    return PeriodRebudget(
      periodStart: periodStart,
      rebalanceDate: DateTime(date.year, date.month, date.day),
      newBaseLimit: newBase,
    );
  }

  Future<void> clearPeriodRebudget() async {
    final p = await prefs;
    await p.remove(_rebudgetPeriodStartKey);
    await p.remove(_rebudgetDateKey);
    await p.remove(_rebudgetNewBaseKey);
  }

  String dailyLimitOverspendKey(DateTime date) =>
      '$_dailyLimitOverspendPrefix${date.year}_${date.month}_${date.day}';

  Future<bool> wasDailyLimitOverspendNotified(DateTime date) async {
    final p = await prefs;
    return p.getBool(dailyLimitOverspendKey(date)) ?? false;
  }

  Future<void> markDailyLimitOverspendNotified(DateTime date) async {
    final p = await prefs;
    await p.setBool(dailyLimitOverspendKey(date), true);
  }
}

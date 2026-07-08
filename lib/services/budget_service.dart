import '../db/budget_repository.dart';
import '../models/budget.dart';
import '../services/category_service.dart';
import 'notification_service.dart';
import 'sync_preferences.dart';
import 'transaction_repository.dart';

class BudgetService {
  BudgetService({
    BudgetRepository? budgetRepository,
    TransactionRepository? transactionRepository,
    NotificationService? notifications,
    SyncPreferences? prefs,
    CategoryService? categoryService,
  })  : _budgets = budgetRepository ?? BudgetRepository(),
        _transactions = transactionRepository ?? TransactionRepository(),
        _notifications = notifications ?? NotificationService.instance,
        _prefs = prefs ?? SyncPreferences(),
        _categories = categoryService ?? CategoryService();

  final BudgetRepository _budgets;
  final TransactionRepository _transactions;
  final NotificationService _notifications;
  final SyncPreferences _prefs;
  final CategoryService _categories;

  final List<String> _queuedAlerts = [];

  Future<void> ensureSeeded() => _budgets.seedDefaultBudgetsIfEmpty();

  Future<Map<String, BudgetStatus>> getCurrentMonthStatus() async {
    await ensureSeeded();
    final active = await _budgets.getActiveBudgets();
    final result = <String, BudgetStatus>{};

    for (final budget in active) {
      final spent = await _categorySpendThisMonth(budget.category);
      final rollover = budget.rolloverEnabled
          ? await _rolloverAmountFor(budget)
          : 0.0;
      final effectiveLimit = budget.monthlyLimit + rollover;
      result[budget.category] = BudgetStatus(
        category: budget.category,
        spent: spent,
        limit: effectiveLimit,
        currency: budget.currency,
        isActive: budget.isActive,
        baseLimit: budget.monthlyLimit,
        rolloverAmount: rollover,
      );
    }
    return result;
  }

  Future<double> _rolloverAmountFor(Budget budget) async {
    if (budget.monthlyLimit <= 0) return 0;
    final lastSpent = await lastMonthSpendForCategory(budget.category);
    final unused = budget.monthlyLimit - lastSpent;
    return unused > 0 ? unused : 0;
  }

  Future<double> _effectiveLimit(Budget budget) async {
    final rollover = budget.rolloverEnabled
        ? await _rolloverAmountFor(budget)
        : 0.0;
    return budget.monthlyLimit + rollover;
  }

  Future<double> _categorySpendThisMonth(String budgetCategory) async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month);
    final expenses = await _transactions.getExpensesInRange(
      from: start,
      to: now,
    );

    return expenses
        .where(
          (tx) => BudgetCategories.normalizeTransactionCategory(
                _categories.getCategoryForTransaction(tx),
              ) ==
              budgetCategory,
        )
        .fold<double>(0, (sum, tx) => sum + tx.amount);
  }

  Future<double> lastMonthSpendForCategory(String budgetCategory) async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month - 1);
    final end = DateTime(now.year, now.month, 0, 23, 59, 59);
    final expenses = await _transactions.getExpensesInRange(
      from: start,
      to: end,
    );
    return expenses
        .where(
          (tx) => BudgetCategories.normalizeTransactionCategory(
                _categories.getCategoryForTransaction(tx),
              ) ==
              budgetCategory,
        )
        .fold<double>(0, (sum, tx) => sum + tx.amount);
  }

  /// Returns category names that triggered a new alert this call.
  Future<List<String>> checkBudgetAlerts() async {
    if (!await _prefs.budgetAlertsEnabled()) return [];

    _queuedAlerts.clear();
    final active = await _budgets.getActiveBudgets();
    final now = DateTime.now();
    final monthKey = '${now.year}_${now.month.toString().padLeft(2, '0')}';

    for (final budget in active) {
      if (budget.monthlyLimit <= 0) continue;
      final spent = await _categorySpendThisMonth(budget.category);
      final limit = await _effectiveLimit(budget);
      final ratio = spent / limit;

      final key80 = 'budget_alert_${budget.category}_${monthKey}_80';
      final key100 = 'budget_alert_${budget.category}_${monthKey}_100';

      if (ratio >= 1.0 && !await _prefs.wasBudgetAlertSent(key100)) {
        await _notifications.sendBudgetAlert(
          category: budget.category,
          percentage: ratio,
          spent: spent,
          limit: limit,
          isOverBudget: true,
        );
        await _prefs.markBudgetAlertSent(key100);
        _queuedAlerts.add(budget.category);
      } else if (ratio >= 0.8 &&
          ratio < 1.0 &&
          !await _prefs.wasBudgetAlertSent(key80)) {
        await _notifications.sendBudgetAlert(
          category: budget.category,
          percentage: ratio,
          spent: spent,
          limit: limit,
          isOverBudget: false,
        );
        await _prefs.markBudgetAlertSent(key80);
        _queuedAlerts.add(budget.category);
      }
    }
    return List.unmodifiable(_queuedAlerts);
  }

  Future<void> checkBudgetsAndNotify(TransactionRepository repository) async {
    await checkBudgetAlerts();
  }

  Future<void> maybeSendDailySummary() async {
    if (!await _prefs.dailySummaryEnabled()) return;
    final active = await _budgets.getActiveBudgets();
    if (active.isEmpty) return;

    final now = DateTime.now();
    final todayKey = 'daily_summary_${now.year}_${now.month}_${now.day}';
    if (await _prefs.wasBudgetAlertSent(todayKey)) return;

    final start = DateTime(now.year, now.month, now.day);
    final todaySpend = await _transactions.getExpensesInRange(
      from: start,
      to: now,
    );
    final spentToday =
        todaySpend.fold<double>(0, (sum, tx) => sum + tx.amount);

    final status = await getCurrentMonthStatus();
    final totalRemaining = status.values
        .where((s) => s.limit > 0)
        .fold<double>(0, (sum, s) => sum + s.remaining);

    await _notifications.showDailySummary(
      spentToday: spentToday,
      remainingBudget: totalRemaining,
    );
    await _prefs.markBudgetAlertSent(todayKey);
  }
}

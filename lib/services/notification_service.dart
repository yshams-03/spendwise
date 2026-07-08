import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    try {
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const settings = InitializationSettings(android: android);
      await _plugin.initialize(settings);
    } catch (_) {
      // Platform plugins unavailable in unit tests.
    }
    _initialized = true;
  }

  Future<void> sendBudgetAlert({
    required String category,
    required double percentage,
    required double spent,
    required double limit,
    required bool isOverBudget,
  }) async {
    await initialize();
    final pct = (percentage * 100).round();
    final title = isOverBudget
        ? 'Over Budget: $category'
        : 'Budget Alert: $category';
    final body = isOverBudget
        ? "You've exceeded your EGP ${limit.toStringAsFixed(0)} monthly $category budget."
        : "You've used $pct% of your EGP ${limit.toStringAsFixed(0)} monthly $category budget.";

    await showBudgetAlert(
      id: category.hashCode + (isOverBudget ? 1000 : 0),
      title: title,
      body: body,
    );
  }

  Future<void> showBudgetAlert({
    required int id,
    required String title,
    required String body,
  }) async {
    await initialize();
    try {
      const details = AndroidNotificationDetails(
        'budget_alerts',
        'Budget Alerts',
        channelDescription: 'Alerts when category budgets are reached',
        importance: Importance.high,
        priority: Priority.high,
      );
      await _plugin.show(id, title, body, const NotificationDetails(android: details));
    } catch (_) {
      // No-op when notifications unavailable (e.g. unit tests).
    }
  }

  Future<void> showDailyLimitOverspend({
    required double spent,
    required double limit,
  }) async {
    await initialize();
    try {
      const details = AndroidNotificationDetails(
        'daily_limit_alerts',
        'Daily Limit Alerts',
        channelDescription: 'Alerts when you exceed your daily spending allowance',
        importance: Importance.high,
        priority: Priority.high,
      );
      await _plugin.show(
        8888,
        'Daily limit exceeded',
        'You spent EGP ${spent.toStringAsFixed(0)} of your '
        'EGP ${limit.toStringAsFixed(0)} allowance today.',
        const NotificationDetails(android: details),
      );
    } catch (_) {}
  }

  Future<void> showDailySummary({
    required double spentToday,
    required double remainingBudget,
  }) async {
    await initialize();
    try {
      const details = AndroidNotificationDetails(
        'daily_summary',
        'Daily Summary',
        channelDescription: 'Evening spending summary',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      );
      await _plugin.show(
        9999,
        'Today\'s Spending',
        'Today you spent EGP ${spentToday.toStringAsFixed(0)}. '
            'Remaining budget: EGP ${remainingBudget.toStringAsFixed(0)}.',
        const NotificationDetails(android: details),
      );
    } catch (_) {}
  }
}

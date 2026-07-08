import 'dart:io';

import '../services/budget_service.dart';
import '../services/daily_limit_service.dart';
import '../services/monthly_analytics_service.dart';
import '../services/sms_service.dart';
import '../services/sync_preferences.dart';
import '../services/transaction_repository.dart';

/// Runs a background SMS sync when the app opens or resumes (if permitted).
class StartupSync {
  const StartupSync._();

  static Future<SyncResult?> runIfPermitted({
    required SmsService smsService,
    required BudgetService budgetService,
    required DailyLimitService dailyLimitService,
    required TransactionRepository repository,
    required MonthlyAnalyticsService monthlyAnalytics,
    required SyncPreferences syncPrefs,
  }) async {
    if (!Platform.isAndroid || smsService.isSyncing) return null;
    if (!await smsService.hasPermission()) return null;

    final mode = await smsService.recommendedSyncMode();
    final result = await smsService.syncInbox(mode: mode);

    if (result.ok) {
      await budgetService.checkBudgetAlerts();
      await budgetService.maybeSendDailySummary();
      await dailyLimitService.recalculateToday();
      await syncPrefs.setWelcomeSyncDismissed(true);
      monthlyAnalytics.invalidateCache();
      repository.invalidateCache();
    }

    return result;
  }
}

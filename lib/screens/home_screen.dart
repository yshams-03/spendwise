import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db/bank_sender_repository.dart';
import '../l10n/app_localizations.dart';
import '../models/daily_limit.dart';
import '../models/monthly_income.dart';
import '../models/period_rebudget.dart';
import '../models/balance_point.dart';
import '../models/budget.dart';
import '../models/transaction.dart';
import '../security/auth_service.dart';
import '../services/balance_service.dart';
import '../services/budget_service.dart';
import '../services/daily_limit_service.dart';
import '../services/monthly_analytics_service.dart';
import '../services/sms_service.dart';
import '../services/sync_preferences.dart';
import '../services/transaction_repository.dart';
import '../navigation/app_routes.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../utils/spending_period.dart';
import '../widgets/animated_count.dart';
import '../widgets/common_widgets.dart';
import '../widgets/empty_states.dart';
import '../widgets/scale_tap.dart';
import '../widgets/rebalance_daily_limit.dart';
import '../widgets/shimmer_skeleton.dart';
import 'budget_setup_screen.dart';
import 'daily_limit_detail_screen.dart';
import 'export_screen.dart';
import 'transaction_detail_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.repository,
    required this.bankSenderRepository,
    required this.balanceService,
    required this.budgetService,
    required this.smsService,
    required this.authService,
    required this.syncPrefs,
    required this.monthlyAnalytics,
    required this.dailyLimitService,
    required this.onOpenTransactions,
    required this.onOpenAnalytics,
    required this.onOpenAnalyticsMonth,
    required this.onOpenSettings,
    this.onDataChanged,
  });

  final TransactionRepository repository;
  final BankSenderRepository bankSenderRepository;
  final BalanceService balanceService;
  final BudgetService budgetService;
  final SmsService smsService;
  final AuthService authService;
  final SyncPreferences syncPrefs;
  final MonthlyAnalyticsService monthlyAnalytics;
  final DailyLimitService dailyLimitService;
  final VoidCallback onOpenTransactions;
  final VoidCallback onOpenAnalytics;
  final void Function(int year, int month) onOpenAnalyticsMonth;
  final VoidCallback onOpenSettings;
  final VoidCallback? onDataChanged;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with AutomaticKeepAliveClientMixin {
  MonthSummary? _summary;
  TodaySummary? _today;
  List<DailySpend> _daily = const [];
  Map<String, double> _categories = const {};
  Map<String, double> _topMerchants = const {};
  Map<String, BudgetStatus> _budgetStatus = const {};
  List<BankTransaction> _recentTransactions = const [];
  List<BalanceSummary> _balances = const [];
  int _activeBanks = -1;
  int _totalTransactions = 0;
  bool _loading = true;
  bool _syncingBalance = false;
  bool _welcomeDismissed = true;
  double _monthBudgetTotal = 0;
  DailyLimit? _dailyLimit;
  MonthlyIncome? _monthlyIncome;
  SpendingPeriod? _spendingPeriod;
  PeriodRebudget? _periodRebudget;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final summary = await widget.repository.currentMonthSummary();
    final today = await widget.repository.todaySummary();
    final daily = await widget.repository.dailySpendLastDays(30);
    final categories = await widget.repository.categoryTotals();
    final merchants = await widget.repository.merchantTotals();
    final budgets = await widget.budgetService.getCurrentMonthStatus();
    final recent = await widget.repository.getAll(limit: 5);
    final totalCount = await widget.repository.countAll();
    final balances = await widget.balanceService.getBalanceSummaries();
    final activeBanks = (await widget.bankSenderRepository.getActiveSenders()).length;
    final welcomeDismissed = await widget.syncPrefs.welcomeSyncDismissed();
    final budgetTotal = budgets.values
        .where((b) => b.isActive)
        .fold<double>(0, (sum, b) => sum + b.limit);
    final monthlyIncome = await widget.dailyLimitService.getMonthlyIncome();
    final spendingPeriod = await widget.dailyLimitService.getCurrentPeriod();
    final periodRebudget = spendingPeriod == null
        ? null
        : await widget.dailyLimitService.getActiveRebudget(spendingPeriod);
    final dailyLimit = monthlyIncome == null
        ? null
        : await widget.dailyLimitService.recalculateToday();
    final top = Map.fromEntries(
      merchants.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value))
        ..take(10),
    );
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _today = today;
      _daily = daily;
      _categories = categories;
      _topMerchants = top;
      _budgetStatus = budgets;
      _recentTransactions = recent;
      _balances = balances;
      _activeBanks = activeBanks;
      _totalTransactions = totalCount;
      _welcomeDismissed = welcomeDismissed;
      _monthBudgetTotal = budgetTotal;
      _monthlyIncome = monthlyIncome;
      _spendingPeriod = spendingPeriod;
      _periodRebudget = periodRebudget;
      _dailyLimit = dailyLimit;
      _loading = false;
    });
  }

  Future<void> _syncForBalance({SyncMode? mode}) async {
    if (_syncingBalance || widget.smsService.isSyncing) return;
    setState(() => _syncingBalance = true);
    final syncMode = mode ?? await widget.smsService.recommendedSyncMode();
    final result = await widget.smsService.syncInbox(mode: syncMode);
    await widget.dailyLimitService.recalculateToday();
    await widget.syncPrefs.setWelcomeSyncDismissed(true);
    widget.monthlyAnalytics.invalidateCache();
    await _load();
    widget.onDataChanged?.call();
    if (mounted) {
      setState(() => _syncingBalance = false);
      final messenger = ScaffoldMessenger.of(context);
      if (result.ok) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              result.saved > 0
                  ? 'Synced ${result.saved} transaction${result.saved == 1 ? '' : 's'}'
                  : 'Scanned ${result.scanned} bank SMS · none new to save. '
                      'Try Settings → Reset sync, then sync again.',
            ),
          ),
        );
      } else {
        messenger.showSnackBar(
          SnackBar(content: Text(result.error ?? 'Sync failed')),
        );
      }
    }
  }

  Future<void> _openBudgetSetup() async {
    final saved = await AppRoutes.push<bool>(
      context,
      BudgetSetupScreen(budgetService: widget.budgetService),
    );
    if (saved == true) await _load();
    widget.onDataChanged?.call();
  }

  Future<void> _openExport() async {
    await AppRoutes.push<void>(
      context,
      ExportScreen(
        repository: widget.repository,
        bankSenderRepository: widget.bankSenderRepository,
        authService: widget.authService,
        onDataChanged: () {
          _load();
          widget.onDataChanged?.call();
        },
      ),
    );
  }

  String _timeAgo(DateTime? when) {
    if (when == null) return '';
    final diff = DateTime.now().difference(when);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} hr ago';
    return '${diff.inDays} d ago';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context)!;
    final currency = NumberFormat.currency(symbol: 'EGP ', decimalDigits: 0);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          IconButton(
            onPressed: widget.onOpenSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: _loading
          ? const HomeSkeleton()
          : _totalTransactions == 0
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (!_welcomeDismissed)
                      _WelcomeSyncCard(
                        syncing: _syncingBalance,
                        onQuick: () => _syncForBalance(mode: SyncMode.quick),
                        onDeep: () => _syncForBalance(mode: SyncMode.deep),
                        onDismiss: () async {
                          await widget.syncPrefs.setWelcomeSyncDismissed(true);
                          if (mounted) setState(() => _welcomeDismissed = true);
                        },
                      ),
                    NoTransactionsEmpty(
                      onAction: () => _syncForBalance(),
                    ),
                  ],
                )
              : RefreshIndicator(
                  color: AppColors.teal,
                  onRefresh: () async {
                    AppHaptics.refreshPop();
                    await _load();
                  },
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (_activeBanks == 0)
                        Card(
                          color: Theme.of(context).colorScheme.errorContainer,
                          child: ListTile(
                            leading: const Icon(Icons.warning_amber_outlined),
                            title: const Text('No banks selected'),
                            subtitle: const Text(
                              'Go to Settings → Bank Senders to choose which banks to parse.',
                            ),
                            onTap: widget.onOpenSettings,
                          ),
                        ),
                      if (_activeBanks == 0) const SizedBox(height: 12),
                      ListenableBuilder(
                        listenable: widget.smsService,
                        builder: (context, _) => _BalanceSection(
                          balances: _balances,
                          syncing:
                              _syncingBalance || widget.smsService.isSyncing,
                          currency: NumberFormat.currency(
                            symbol: 'EGP ',
                            decimalDigits: 2,
                          ),
                          timeAgo: _timeAgo,
                          onSync: _syncForBalance,
                        ),
                      ),
                      if (_dailyLimit != null &&
                          _monthlyIncome != null &&
                          _spendingPeriod != null) ...[
                        const SizedBox(height: 16),
                        _DailyAllowanceCard(
                          limit: _dailyLimit!,
                          income: _monthlyIncome!,
                          period: _spendingPeriod!,
                          periodRebudget: _periodRebudget,
                          currency: NumberFormat.currency(
                            symbol: 'EGP ',
                            decimalDigits: 2,
                          ),
                          dailyLimitService: widget.dailyLimitService,
                          onRebalanced: _load,
                          onTap: () {
                            AppRoutes.push<void>(
                              context,
                              DailyLimitDetailScreen(
                                dailyLimitService: widget.dailyLimitService,
                              ),
                            );
                          },
                        ),
                      ] else if (_monthlyIncome == null) ...[
                        const SizedBox(height: 16),
                        Card(
                          child: ListTile(
                            leading: const Icon(Icons.account_balance_wallet_outlined),
                            title: const Text('Daily Allowance'),
                            subtitle: const Text(
                              'Set monthly income in Settings to enable daily limits',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: widget.onOpenSettings,
                          ),
                        ),
                      ],
                      if (_today != null) ...[
                        const SizedBox(height: 16),
                        _TodaySpendingCard(
                          summary: _today!,
                          currency: NumberFormat.currency(
                            symbol: 'EGP ',
                            decimalDigits: 0,
                          ),
                          dayComparisonLabel: l10n.dayComparison,
                          transactionsLabel:
                              l10n.transactionsToday(_today!.transactionCount),
                        ),
                      ],
                      if (_summary != null) ...[
                        const SizedBox(height: 16),
                        _MonthPreviewCard(
                          spent: _summary!.totalSpent,
                          budget: _monthBudgetTotal,
                          currency: currency,
                          onTap: () {
                            final now = DateTime.now();
                            widget.onOpenAnalyticsMonth(now.year, now.month);
                          },
                        ),
                      ],
                      const SizedBox(height: 24),
                      Text(l10n.thisMonth, style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: StatCard(
                              label: l10n.totalSpent,
                              value: currency.format(_summary!.totalSpent),
                              icon: Icons.arrow_upward,
                              color: AppColors.error,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: StatCard(
                              label: l10n.totalIncome,
                              value: currency.format(_summary!.totalIncome),
                              icon: Icons.arrow_downward,
                              color: AppColors.success,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: StatCard(
                              label: l10n.netSavings,
                              value: currency.format(_summary!.netSavings),
                              icon: Icons.savings_outlined,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: StatCard(
                              label: l10n.transactionCount,
                              value: '${_summary!.transactionCount}',
                              icon: Icons.receipt_long_outlined,
                            ),
                          ),
                        ],
                      ),
                      if (_summary!.percentChangeVsLastMonth != null) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              _summary!.percentChangeVsLastMonth! >= 0
                                  ? Icons.trending_up
                                  : Icons.trending_down,
                              color: _summary!.percentChangeVsLastMonth! >= 0
                                  ? AppColors.error
                                  : AppColors.success,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${_summary!.percentChangeVsLastMonth!.abs().toStringAsFixed(1)}% ${l10n.monthComparison}',
                            ),
                          ],
                        ),
                      ],
                      if (_budgetStatus.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(l10n.budget, style: Theme.of(context).textTheme.titleMedium),
                            TextButton(
                              onPressed: _openBudgetSetup,
                              child: const Text('Manage'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 120,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _budgetStatus.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 12),
                            itemBuilder: (context, index) {
                              final status = _budgetStatus.values.elementAt(index);
                              return _BudgetStatusCard(status: status);
                            },
                          ),
                        ),
                      ] else ...[
                        const SizedBox(height: 24),
                        Card(
                          child: ListTile(
                            leading: const Icon(Icons.savings_outlined),
                            title: const Text('Set your first budget'),
                            subtitle: const Text('Track monthly limits by category'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: _openBudgetSetup,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      ListenableBuilder(
                        listenable: widget.smsService,
                        builder: (context, _) => _QuickActionsRow(
                          onSync: _syncForBalance,
                          onExport: _openExport,
                          onBudget: _openBudgetSetup,
                          syncing:
                              _syncingBalance || widget.smsService.isSyncing,
                        ),
                      ),
                      if (_recentTransactions.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Recent Transactions', style: Theme.of(context).textTheme.titleMedium),
                            TextButton(
                              onPressed: widget.onOpenTransactions,
                              child: const Text('View All'),
                            ),
                          ],
                        ),
                        ..._recentTransactions.map(
                          (tx) => GestureDetector(
                            onTap: () => showTransactionDetailSheet(
                              context,
                              tx,
                              onCategoryChanged: (id, category) async {
                                await widget.repository.setCategory(id, category);
                                await _load();
                              },
                              onNoteChanged: (id, note) async {
                                await widget.repository.setNote(id, note);
                                await _load();
                              },
                            ),
                            child: TransactionTile(transaction: tx),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      Text(l10n.byCategory, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 200,
                        child: _categories.isEmpty
                            ? Text(l10n.noTransactions)
                            : PieChart(
                                PieChartData(
                                  sectionsSpace: 2,
                                  centerSpaceRadius: 40,
                                  sections: _pieSections(_categories),
                                ),
                              ),
                      ),
                      const SizedBox(height: 24),
                      Text(l10n.spendingTrend, style: Theme.of(context).textTheme.titleMedium),
                      Text(l10n.last30Days, style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 180,
                        child: _LineTrendChart(daily: _daily),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(l10n.topMerchants, style: Theme.of(context).textTheme.titleMedium),
                          TextButton(onPressed: widget.onOpenAnalytics, child: Text(l10n.analytics)),
                        ],
                      ),
                      if (_topMerchants.isEmpty)
                        Text(l10n.noTransactions)
                      else
                        SizedBox(
                          height: 200,
                          child: _MerchantBarChart(merchants: _topMerchants),
                        ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: widget.onOpenTransactions,
                        icon: const Icon(Icons.receipt_long_outlined),
                        label: Text(l10n.transactions),
                      ),
                    ],
                  ),
                ),
    );
  }

  List<PieChartSectionData> _pieSections(Map<String, double> data) {
    final total = data.values.fold(0.0, (a, b) => a + b);
    if (total == 0) return [];
    final colors = [
      AppColors.primary,
      AppColors.accent,
      AppColors.success,
      AppColors.error,
      Colors.indigo,
      Colors.pink,
    ];
    var i = 0;
    return data.entries.map((e) {
      final c = colors[i++ % colors.length];
      return PieChartSectionData(
        color: c,
        value: e.value,
        title: '${(e.value / total * 100).toStringAsFixed(0)}%',
        radius: 50,
        titleStyle: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
      );
    }).toList();
  }
}

class _TodaySpendingCard extends StatelessWidget {
  const _TodaySpendingCard({
    required this.summary,
    required this.currency,
    required this.dayComparisonLabel,
    required this.transactionsLabel,
  });

  final TodaySummary summary;
  final NumberFormat currency;
  final String dayComparisonLabel;
  final String transactionsLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final pct = summary.percentChangeVsYesterday;
    final dateLabel = DateFormat('EEEE, MMM d').format(DateTime.now());

    return Card(
      color: scheme.primaryContainer.withValues(alpha: 0.35),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.today_outlined, color: scheme.primary),
                const SizedBox(width: 8),
                Text(l10n.todaySpending, style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                Text(
                  dateLabel,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              currency.format(summary.spentToday),
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.error,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.spentToday,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.receipt_long_outlined, size: 16, color: scheme.onSurfaceVariant),
                const SizedBox(width: 6),
                Text(
                  transactionsLabel,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (pct != null) ...[
                  const Spacer(),
                  Icon(
                    pct >= 0 ? Icons.trending_up : Icons.trending_down,
                    size: 16,
                    color: pct >= 0 ? AppColors.error : AppColors.success,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${pct.abs().toStringAsFixed(0)}% $dayComparisonLabel',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: pct >= 0 ? AppColors.error : AppColors.success,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BalanceSection extends StatelessWidget {
  const _BalanceSection({
    required this.balances,
    required this.syncing,
    required this.currency,
    required this.timeAgo,
    required this.onSync,
  });

  final List<BalanceSummary> balances;
  final bool syncing;
  final NumberFormat currency;
  final String Function(DateTime?) timeAgo;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gradientColors = isDark
        ? [AppColors.tealDark, AppColors.teal]
        : [AppColors.teal, AppColors.tealLight];

    if (balances.isEmpty) {
      return Card(
        child: InkWell(
          onTap: syncing ? null : onSync,
          borderRadius: BorderRadius.circular(AppShapes.cardRadius),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              children: [
                Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 32,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sync SMS to see your balance',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        syncing ? 'Syncing…' : 'Tap to scan your inbox',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                if (syncing)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      );
    }

    final total = balances.fold(0.0, (sum, b) => sum + b.balance);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Available Balance', style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: AppSpacing.sm),
        if (balances.length > 1)
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppShapes.cardRadius),
              gradient: LinearGradient(colors: gradientColors),
              boxShadow: [
                BoxShadow(
                  color: AppColors.teal.withValues(alpha: 0.2),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Available Balance',
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                color: Colors.white.withValues(alpha: 0.9),
                              ),
                        ),
                        AnimatedCount(
                          value: total,
                          formatter: (v) => currency.format(v),
                          style: Theme.of(context).textTheme.displayLarge?.copyWith(
                                color: Colors.white,
                              ),
                        ),
                        Text(
                          'Across ${balances.length} accounts',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.savings_outlined,
                    size: 36,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ],
              ),
            ),
          ),
        if (balances.length > 1) const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: 148,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(
              parent: PageScrollPhysics(),
            ),
            itemCount: balances.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
            itemBuilder: (context, index) {
              final b = balances[index];
              final trendIcon = switch (b.trend) {
                BalanceTrend.up => Icons.arrow_upward,
                BalanceTrend.down => Icons.arrow_downward,
                BalanceTrend.unchanged => Icons.remove,
                BalanceTrend.unknown => Icons.remove,
              };
              final trendColor = switch (b.trend) {
                BalanceTrend.up => AppColors.success,
                BalanceTrend.down => AppColors.error,
                BalanceTrend.unchanged => Colors.grey,
                BalanceTrend.unknown => Colors.grey,
              };

              return SizedBox(
                width: MediaQuery.sizeOf(context).width * 0.82,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppShapes.cardRadius),
                    gradient: LinearGradient(colors: gradientColors),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.teal.withValues(alpha: 0.2),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.label,
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                color: Colors.white.withValues(alpha: 0.9),
                              ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const Spacer(),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: AnimatedCount(
                                value: b.balance,
                                formatter: (v) => currency.format(v),
                                style: Theme.of(context).textTheme.displayMedium?.copyWith(
                                      color: Colors.white,
                                    ),
                              ),
                            ),
                            Icon(trendIcon, color: trendColor, size: 20),
                          ],
                        ),
                        if (b.lastUpdated != null)
                          Text(
                            timeAgo(b.lastUpdated),
                            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.8),
                                ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _BudgetStatusCard extends StatefulWidget {
  const _BudgetStatusCard({required this.status});

  final BudgetStatus status;

  @override
  State<_BudgetStatusCard> createState() => _BudgetStatusCardState();
}

class _BudgetStatusCardState extends State<_BudgetStatusCard> {
  Color _barColor(double pct) {
    if (pct > 1) return Colors.purple;
    if (pct >= 0.8) return AppColors.error;
    if (pct >= 0.6) return AppColors.warning;
    return AppColors.success;
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.status;
    final pct = status.percentage.clamp(0.0, 1.2);
    final barPct = pct.clamp(0.0, 1.0);
    final currency = NumberFormat.currency(symbol: 'EGP ', decimalDigits: 0);
    return SizedBox(
      width: 200,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(BudgetCategories.iconFor(status.category), size: 18),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      status.category,
                      style: Theme.of(context).textTheme.labelLarge,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppShapes.chipRadius),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: barPct),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) {
                    return LinearProgressIndicator(
                      value: value,
                      minHeight: 8,
                      backgroundColor:
                          Theme.of(context).colorScheme.surfaceContainerHighest,
                      color: _barColor(status.percentage),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${currency.format(status.spent)} / ${currency.format(status.limit)}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              if (status.rolloverAmount > 0)
                Text(
                  '+${currency.format(status.rolloverAmount)} rolled over',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.success,
                      ),
                ),
              Text(
                '${(status.percentage * 100).toStringAsFixed(0)}% used',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionsRow extends StatelessWidget {
  const _QuickActionsRow({
    required this.onSync,
    required this.onExport,
    required this.onBudget,
    required this.syncing,
  });

  final VoidCallback onSync;
  final VoidCallback onExport;
  final VoidCallback onBudget;
  final bool syncing;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _QuickAction(
          icon: syncing ? Icons.hourglass_top : Icons.sync,
          label: 'Sync SMS',
          onTap: syncing ? null : onSync,
        ),
        _QuickAction(icon: Icons.upload_file, label: 'Export', onTap: onExport),
        _QuickAction(icon: Icons.savings_outlined, label: 'Budget', onTap: onBudget),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gradient = isDark
        ? [AppColors.tealDark, AppColors.teal]
        : [AppColors.teal, AppColors.tealLight];

    return ScaleTap(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: gradient),
              boxShadow: [
                BoxShadow(
                  color: AppColors.teal.withValues(alpha: 0.25),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(label, style: Theme.of(context).textTheme.labelMedium),
        ],
      ),
    );
  }
}

class _LineTrendChart extends StatelessWidget {
  const _LineTrendChart({required this.daily});

  final List<DailySpend> daily;

  @override
  Widget build(BuildContext context) {
    if (daily.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final spots = [
      for (var i = 0; i < daily.length; i++)
        FlSpot(i.toDouble(), daily[i].amount),
    ];
    final maxY = daily.map((d) => d.amount).fold(0.0, (a, b) => a > b ? a : b);

    return LineChart(
      LineChartData(
        maxY: maxY == 0 ? 100 : maxY * 1.2,
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: scheme.primary,
            barWidth: 3,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: scheme.primary.withValues(alpha: 0.1),
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeSyncCard extends StatelessWidget {
  const _WelcomeSyncCard({
    required this.syncing,
    required this.onQuick,
    required this.onDeep,
    required this.onDismiss,
  });

  final bool syncing;
  final VoidCallback onQuick;
  final VoidCallback onDeep;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Dismissible(
      key: const ValueKey('welcome_sync'),
      direction: DismissDirection.horizontal,
      onDismissed: (_) => onDismiss(),
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.md),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppShapes.cardRadius),
          gradient: LinearGradient(
            colors: [
              AppColors.amber.withValues(alpha: 0.15),
              Theme.of(context).colorScheme.primaryContainer,
            ],
          ),
          border: Border.all(color: AppColors.amber, width: 1.5),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.8, end: 1.0),
                    duration: const Duration(milliseconds: 800),
                    curve: Curves.easeInOut,
                    builder: (context, scale, child) {
                      return Transform.scale(scale: scale, child: child);
                    },
                    child: const Icon(Icons.sms_outlined, size: 32, color: AppColors.teal),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      l10n.welcomeSyncTitle,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(l10n.welcomeSyncBody, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: syncing ? null : onDeep,
                child: Text(l10n.syncFullYear),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                onPressed: syncing ? null : onQuick,
                child: Text(l10n.syncLast30Days),
              ),
              TextButton(onPressed: onDismiss, child: Text(l10n.skipForNow)),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthPreviewCard extends StatelessWidget {
  const _MonthPreviewCard({
    required this.spent,
    required this.budget,
    required this.currency,
    required this.onTap,
  });

  final double spent;
  final double budget;
  final NumberFormat currency;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final budgetLabel =
        budget > 0 ? currency.format(budget) : l10n.noBudgetSet;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.thisMonth, style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 4),
                    Text(
                      '${currency.format(spent)} spent / $budgetLabel budget',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _MerchantBarChart extends StatelessWidget {
  const _MerchantBarChart({required this.merchants});

  final Map<String, double> merchants;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final entries = merchants.entries.toList();
    final maxY = entries.fold(0.0, (m, e) => e.value > m ? e.value : m);

    return BarChart(
      BarChartData(
        maxY: maxY == 0 ? 100 : maxY * 1.2,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        barGroups: [
          for (var i = 0; i < entries.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: entries[i].value,
                  color: scheme.secondary,
                  width: 12,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DailyAllowanceCard extends StatelessWidget {
  const _DailyAllowanceCard({
    required this.limit,
    required this.income,
    required this.period,
    required this.currency,
    required this.dailyLimitService,
    required this.onRebalanced,
    required this.onTap,
    this.periodRebudget,
  });

  final DailyLimit limit;
  final MonthlyIncome income;
  final SpendingPeriod period;
  final PeriodRebudget? periodRebudget;
  final NumberFormat currency;
  final DailyLimitService dailyLimitService;
  final VoidCallback onRebalanced;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pct = limit.effectiveLimit <= 0
        ? 0.0
        : (limit.spent / limit.effectiveLimit).clamp(0.0, 1.0);
    final isResetDay = SpendingPeriod.isResetDay(limit.date, income.resetDay);
    final tomorrowBase = limit.baseLimit;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppShapes.cardRadius),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Daily Allowance',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      if (periodRebudget != null)
                        RebalancedChip(rebudget: periodRebudget!),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Period: ${period.formatLabel(includeYear: false)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    'Income: ${currency.format(income.amount)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (isResetDay) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Text('🎉'),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Fresh start! Your daily limit has reset to '
                            '${currency.format(limit.baseLimit)}',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: AppColors.success,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const Divider(height: 24),
                  Text('Base: ${currency.format(limit.baseLimit)} / day'),
                  if (limit.carriedOver != 0)
                    Text(
                      'Carryover: ${currency.format(limit.carriedOver)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  const SizedBox(height: 8),
                  Text('Spent today: ${currency.format(limit.spent)}'),
                  Text(
                    'Remaining: ${currency.format(limit.remaining)}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: limit.isOverspent ? AppColors.error : AppColors.success,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: pct,
                      minHeight: 8,
                      backgroundColor: scheme.surfaceContainerHighest,
                      color: limit.isOverspent ? AppColors.error : scheme.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Tomorrow: ${currency.format(tomorrowBase + limit.remaining)} '
                    '(if you stay within today)',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            RebalanceDailyLimitButton(
              service: dailyLimitService,
              onRebalanced: onRebalanced,
              compact: true,
            ),
          ],
        ),
      ),
    );
  }
}

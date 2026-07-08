import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/daily_limit.dart';
import '../models/monthly_income.dart';
import '../models/period_rebudget.dart';
import '../services/daily_limit_service.dart';
import '../theme/app_theme.dart';
import '../utils/spending_period.dart';
import '../widgets/rebalance_daily_limit.dart';

class DailyLimitDetailScreen extends StatefulWidget {
  const DailyLimitDetailScreen({super.key, required this.dailyLimitService});

  final DailyLimitService dailyLimitService;

  @override
  State<DailyLimitDetailScreen> createState() => _DailyLimitDetailScreenState();
}

class _DailyLimitDetailScreenState extends State<DailyLimitDetailScreen> {
  MonthlyIncome? _income;
  SpendingPeriod? _period;
  PeriodRebudget? _periodRebudget;
  List<DailyLimit> _limits = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final income = await widget.dailyLimitService.getMonthlyIncome();
    final period = await widget.dailyLimitService.getCurrentPeriod();
    final periodRebudget = period == null
        ? null
        : await widget.dailyLimitService.getActiveRebudget(period);
    final limits = period == null
        ? <DailyLimit>[]
        : await widget.dailyLimitService.getPeriodLimits(period);
    if (!mounted) return;
    setState(() {
      _income = income;
      _period = period;
      _periodRebudget = periodRebudget;
      _limits = limits;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat.currency(symbol: 'EGP ', decimalDigits: 2);
    final income = _income;
    final period = _period;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Allowance'),
        actions: [
          if (_periodRebudget != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Center(child: RebalancedChip(rebudget: _periodRebudget!)),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : income == null || period == null
              ? const Center(child: Text('Set monthly income in Settings first.'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        'Period: ${period.formatLabel()}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 16),
                      _PeriodSummary(
                        period: period,
                        limits: _limits,
                        income: income,
                        currency: currency,
                      ),
                      const SizedBox(height: 16),
                      RebalanceDailyLimitButton(
                        service: widget.dailyLimitService,
                        onRebalanced: _load,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Daily breakdown',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      _PeriodCalendarGrid(
                        period: period,
                        limits: _limits,
                      ),
                      const SizedBox(height: 16),
                      ..._limits.map(
                        (limit) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(DateFormat('EEE, d MMM').format(limit.date)),
                          subtitle: Text(
                            'Spent ${currency.format(limit.spent)} · '
                            'Limit ${currency.format(limit.effectiveLimit)}',
                          ),
                          trailing: Text(
                            currency.format(limit.remaining),
                            style: TextStyle(
                              color: limit.isOverspent
                                  ? AppColors.error
                                  : AppColors.success,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}

class _PeriodSummary extends StatelessWidget {
  const _PeriodSummary({
    required this.period,
    required this.limits,
    required this.income,
    required this.currency,
  });

  final SpendingPeriod period;
  final List<DailyLimit> limits;
  final MonthlyIncome income;
  final NumberFormat currency;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final elapsed = limits.where((l) => !l.date.isAfter(today)).length;
    final remainingDays = period.daysInPeriod - elapsed;
    final totalSpent = limits.fold<double>(0, (s, l) => s + l.spent);
    final avgPerDay = elapsed == 0 ? 0.0 : totalSpent / elapsed;
    final projected = avgPerDay * period.daysInPeriod;
    final projectedDelta = income.amount - projected;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Days elapsed: $elapsed · remaining: $remainingDays'),
            const SizedBox(height: 8),
            Text('Average spent/day: ${currency.format(avgPerDay)}'),
            const SizedBox(height: 8),
            Text('Projected period spend: ${currency.format(projected)}'),
            const SizedBox(height: 8),
            Text(
              projectedDelta >= 0
                  ? 'At this pace you will save ${currency.format(projectedDelta)} this period'
                  : 'At this pace you will overspend ${currency.format(projectedDelta.abs())} this period',
              style: TextStyle(
                color: projectedDelta >= 0 ? AppColors.success : AppColors.error,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PeriodCalendarGrid extends StatelessWidget {
  const _PeriodCalendarGrid({
    required this.period,
    required this.limits,
  });

  final SpendingPeriod period;
  final List<DailyLimit> limits;

  @override
  Widget build(BuildContext context) {
    final byDate = {for (final l in limits) DailyLimit.dateKey(l.date): l};
    final firstWeekday = period.start.weekday % 7;
    final cells = <Widget>[
      for (var i = 0; i < firstWeekday; i++)
        const SizedBox(width: 36, height: 36),
      for (final day in period.days)
        _DayCell(
          limit: byDate[DailyLimit.dateKey(day)],
          label: '${day.day}',
        ),
    ];

    return Wrap(spacing: 8, runSpacing: 8, children: cells);
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.limit, required this.label});

  final DailyLimit? limit;
  final String label;

  @override
  Widget build(BuildContext context) {
    Color bg = Theme.of(context).colorScheme.surfaceContainerHighest;
    if (limit != null) {
      if (limit!.isOverspent) {
        bg = AppColors.error.withValues(alpha: 0.2);
      } else if (limit!.remaining > 0) {
        bg = AppColors.success.withValues(alpha: 0.2);
      } else {
        bg = AppColors.accent.withValues(alpha: 0.2);
      }
    }

    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label, style: Theme.of(context).textTheme.labelMedium),
    );
  }
}

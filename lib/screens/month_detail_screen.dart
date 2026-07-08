import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../models/monthly_summary.dart';
import '../models/transaction.dart';
import '../services/export_service.dart';
import '../services/monthly_analytics_service.dart';
import '../theme/app_theme.dart';

class MonthDetailScreen extends StatefulWidget {
  const MonthDetailScreen({
    super.key,
    required this.analyticsService,
    required this.exportService,
    required this.year,
    required this.month,
  });

  final MonthlyAnalyticsService analyticsService;
  final ExportService exportService;
  final int year;
  final int month;

  @override
  State<MonthDetailScreen> createState() => _MonthDetailScreenState();
}

class _MonthDetailScreenState extends State<MonthDetailScreen> {
  MonthlySummary? _summary;
  Map<DateTime, double> _dailySpend = const {};
  Map<DateTime, List<BankTransaction>> _byDay = const {};
  bool _loading = true;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final summary =
        await widget.analyticsService.getMonthSummary(widget.year, widget.month);
    final daily = await widget.analyticsService.dailySpendForMonth(
      widget.year,
      widget.month,
    );
    final txs = await widget.analyticsService.getMonthTransactions(
      widget.year,
      widget.month,
    );
    final grouped = <DateTime, List<BankTransaction>>{};
    for (final tx in txs) {
      final when = tx.timestamp ??
          (tx.smsDate != null
              ? DateTime.fromMillisecondsSinceEpoch(tx.smsDate!)
              : tx.parsedAt);
      final key = DateTime(when.year, when.month, when.day);
      grouped.putIfAbsent(key, () => []).add(tx);
    }
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _dailySpend = daily;
      _byDay = grouped;
      _loading = false;
    });
  }

  Future<void> _exportMonth() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    final (start, end) =
        MonthlyAnalyticsService.monthRange(widget.year, widget.month);
    try {
      final result = await widget.exportService.exportTransactions(
        format: ExportFormat.csv,
        startDate: start,
        endDate: end,
      );
      await widget.exportService.shareExport(result.path);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final currency = NumberFormat.currency(symbol: 'EGP ', decimalDigits: 2);
    final dayFmt = DateFormat('EEE, MMM d');

    return Scaffold(
      appBar: AppBar(
        title: Text(_summary?.monthName ?? ''),
        actions: [
          IconButton(
            onPressed: _exporting ? null : _exportMonth,
            icon: _exporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.ios_share_outlined),
            tooltip: l10n.exportCsv,
          ),
        ],
      ),
      body: _loading || _summary == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _StatTile(
                          label: l10n.totalSpent,
                          value: currency.format(_summary!.totalSpent),
                          color: AppColors.error,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatTile(
                          label: l10n.totalIncome,
                          value: currency.format(_summary!.totalIncome),
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(l10n.byCategory,
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  ..._summary!.categoryBreakdown.entries.map(
                    (e) {
                      final total = _summary!.totalSpent;
                      final pct = total == 0 ? 0.0 : e.value / total * 100;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(e.key),
                        subtitle: Text('${pct.toStringAsFixed(0)}%'),
                        trailing: Text(currency.format(e.value)),
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  Text('Daily activity',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  ...() {
                    final entries = _byDay.entries.toList()
                      ..sort((a, b) => b.key.compareTo(a.key));
                    return entries.map((entry) {
                      final dayTotal = _dailySpend[entry.key] ?? 0;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    dayFmt.format(entry.key),
                                    style:
                                        Theme.of(context).textTheme.titleSmall,
                                  ),
                                ),
                                Text(currency.format(dayTotal)),
                              ],
                            ),
                          ),
                          ...entry.value.take(50).map(
                                (tx) => ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    tx.merchant ??
                                        tx.counterparty ??
                                        tx.bankName,
                                  ),
                                  trailing: Text(
                                    currency.format(tx.amount),
                                    style: TextStyle(
                                      color: tx.isExpense
                                          ? AppColors.error
                                          : AppColors.success,
                                    ),
                                  ),
                                ),
                              ),
                          const Divider(),
                        ],
                      );
                    });
                  }(),
                ],
              ),
            ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(
              value,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(color: color, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}

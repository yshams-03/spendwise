import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../models/balance_point.dart';
import '../models/monthly_summary.dart';
import '../services/export_service.dart';
import '../services/monthly_analytics_service.dart';
import '../navigation/app_routes.dart';
import '../theme/app_theme.dart';
import '../widgets/shimmer_skeleton.dart';
import 'month_detail_screen.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({
    super.key,
    required this.analyticsService,
    required this.exportService,
    this.initialYear,
    this.initialMonth,
  });

  final MonthlyAnalyticsService analyticsService;
  final ExportService exportService;
  final int? initialYear;
  final int? initialMonth;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen>
    with AutomaticKeepAliveClientMixin {
  static const _allTimeKey = 'all';

  List<MonthlySummary> _months = const [];
  MonthlySummary? _selected;
  MonthComparison? _comparison;
  List<BalancePoint> _balanceTrend = const [];
  bool _allTime = false;
  bool _customRange = false;
  DateTime? _customStart;
  DateTime? _customEnd;
  bool _loading = true;
  bool _loadingMore = false;
  int _monthOffset = 0;
  int _totalMonths = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load(initial: true);
  }

  Future<void> _load({bool initial = false}) async {
    if (initial) {
      setState(() => _loading = true);
      _monthOffset = 0;
      _months = [];
    }
    final months = await widget.analyticsService.getAvailableMonths(
      limit: 12,
      offset: _monthOffset,
    );
    _totalMonths = await widget.analyticsService.countAvailableMonths();
    if (!mounted) return;

    _months = initial ? months : [..._months, ...months];
    _monthOffset = _months.length;

    if (initial && widget.initialYear != null && widget.initialMonth != null) {
      _allTime = false;
      _selected = await widget.analyticsService.getMonthSummary(
        widget.initialYear!,
        widget.initialMonth!,
      );
    } else if (_selected == null && _months.isNotEmpty) {
      _selected = _months.first;
      _allTime = false;
    }

    await _loadSelection();
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _loadSelection() async {
    if (_allTime) {
      _comparison = null;
      _balanceTrend = const [];
      return;
    }
    if (_customRange) {
      _comparison = null;
      final start = _customStart;
      final end = _customEnd;
      if (start == null || end == null) {
        _balanceTrend = const [];
        return;
      }
      _balanceTrend = await widget.analyticsService.balanceTrendForRange(
        start,
        end,
      );
      return;
    }
    final selected = _selected;
    if (selected == null) return;
    _comparison = await widget.analyticsService.compareWithPreviousMonth(
      selected.year,
      selected.month,
    );
    _balanceTrend = await widget.analyticsService.balanceTrendForMonth(
      selected.year,
      selected.month,
    );
  }

  Future<void> _selectMonth(MonthlySummary month) async {
    setState(() {
      _allTime = false;
      _customRange = false;
      _selected = month;
      _loading = true;
    });
    await _loadSelection();
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _selectAllTime() async {
    setState(() {
      _allTime = true;
      _customRange = false;
      _selected = null;
      _comparison = null;
      _balanceTrend = const [];
    });
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      initialDateRange: _customStart != null && _customEnd != null
          ? DateTimeRange(start: _customStart!, end: _customEnd!)
          : DateTimeRange(
              start: DateTime(now.year, now.month, 1),
              end: now,
            ),
    );
    if (picked == null) return;

    setState(() {
      _loading = true;
      _allTime = false;
      _customRange = true;
    });

    final label = MonthlyAnalyticsService.formatDateRangeLabel(
      picked.start,
      picked.end,
    );
    final summary = await widget.analyticsService.getDateRangeSummary(
      picked.start,
      picked.end,
      label: label,
    );
    if (!mounted) return;
    setState(() {
      _customStart = picked.start;
      _customEnd = picked.end;
      _selected = summary;
    });
    await _loadSelection();
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _loadMoreMonths() async {
    if (_loadingMore || _months.length >= _totalMonths) return;
    setState(() => _loadingMore = true);
    final more = await widget.analyticsService.getAvailableMonths(
      limit: 12,
      offset: _monthOffset,
    );
    if (!mounted) return;
    setState(() {
      _months = [..._months, ...more];
      _monthOffset = _months.length;
      _loadingMore = false;
    });
  }

  void _openMonthDetail() {
    final selected = _selected;
    if (selected == null || _customRange) return;
    AppRoutes.push<void>(
      context,
      MonthDetailScreen(
        analyticsService: widget.analyticsService,
        exportService: widget.exportService,
        year: selected.year,
        month: selected.month,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context)!;
    final currency = NumberFormat.currency(symbol: 'EGP ', decimalDigits: 0);

    if (_loading && _months.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.analytics)),
        body: const AnalyticsSkeleton(),
      );
    }

    final summary = _selected;
    final categories = _allTime
        ? _aggregateCategories()
        : summary?.categoryBreakdown ?? const {};
    final merchants = _allTime
        ? _aggregateMerchants()
        : summary?.topMerchants ?? const {};

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.analytics),
        actions: [
          if (!_allTime && !_customRange && summary != null)
            TextButton(
              onPressed: _openMonthDetail,
              child: Text(l10n.viewFullReport),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(initial: true),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final month in _months)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(month.shortLabel),
                        selected: !_allTime &&
                            !_customRange &&
                            summary?.year == month.year &&
                            summary?.month == month.month,
                        onSelected: (_) => _selectMonth(month),
                      ),
                    ),
                  ChoiceChip(
                    label: Text(l10n.customRange),
                    selected: _customRange,
                    onSelected: (_) => _pickCustomRange(),
                  ),
                  ChoiceChip(
                    label: Text(l10n.allTime),
                    selected: _allTime,
                    onSelected: (_) => _selectAllTime(),
                  ),
                ],
              ),
            ),
            if (_months.length < _totalMonths) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _loadingMore ? null : _loadMoreMonths,
                  child: Text(_loadingMore ? '...' : l10n.loadMoreMonths),
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (!_allTime && summary != null) ...[
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.6,
                children: [
                  _SummaryCard(
                    label: l10n.totalSpent,
                    value: currency.format(summary.totalSpent),
                    color: AppColors.error,
                  ),
                  _SummaryCard(
                    label: l10n.totalIncome,
                    value: currency.format(summary.totalIncome),
                    color: AppColors.success,
                  ),
                  _SummaryCard(
                    label: l10n.netSavings,
                    value: currency.format(summary.netSavings),
                    color: summary.netSavings >= 0
                        ? AppColors.success
                        : AppColors.error,
                  ),
                  _SummaryCard(
                    label: l10n.transactionCount,
                    value: '${summary.transactionCount}',
                    color: AppColors.primary,
                  ),
                ],
              ),
              if (_comparison != null && !_customRange) ...[
                const SizedBox(height: 16),
                _MonthComparisonCard(
                  comparison: _comparison!,
                  currency: currency,
                ),
              ],
            ] else
              Text(
                l10n.allTimeAnalyticsHint,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            const SizedBox(height: 24),
            Text(l10n.byCategory, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            if (categories.isEmpty)
              Text(l10n.noTransactions)
            else ...[
              SizedBox(
                height: 220,
                child: PieChart(
                  PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: 36,
                    sections: _buildSections(categories),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ...categories.entries.map(
                (e) => ListTile(
                  title: Text(e.key),
                  trailing: Text(currency.format(e.value)),
                ),
              ),
            ],
            const SizedBox(height: 24),
            Text(l10n.topMerchants, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            if (merchants.isEmpty)
              Text(l10n.noTransactions)
            else
              ...merchants.entries.take(8).map(
                    (e) => ListTile(
                      title: Text(e.key),
                      trailing: Text(currency.format(e.value)),
                    ),
                  ),
            if (!_allTime && summary != null) ...[
              const SizedBox(height: 24),
              Text('Balance trend', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              if (_balanceTrend.isEmpty)
                Text(l10n.balanceNotAvailableForPeriod)
              else
                SizedBox(
                  height: 200,
                  child: _MonthBalanceChart(points: _balanceTrend),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Map<String, double> _aggregateCategories() {
    final totals = <String, double>{};
    for (final m in _months) {
      for (final e in m.categoryBreakdown.entries) {
        totals[e.key] = (totals[e.key] ?? 0) + e.value;
      }
    }
    return totals;
  }

  Map<String, double> _aggregateMerchants() {
    final totals = <String, double>{};
    for (final m in _months) {
      for (final e in m.topMerchants.entries) {
        totals[e.key] = (totals[e.key] ?? 0) + e.value;
      }
    }
    final sorted = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(sorted.take(10));
  }

  List<PieChartSectionData> _buildSections(Map<String, double> data) {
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
    return data.entries.map((entry) {
      final color = colors[i % colors.length];
      i++;
      final pct = (entry.value / total * 100);
      return PieChartSectionData(
        color: color,
        value: entry.value,
        title: '${pct.toStringAsFixed(0)}%',
        radius: 56,
        titleStyle: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      );
    }).toList();
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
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
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthComparisonCard extends StatelessWidget {
  const _MonthComparisonCard({
    required this.comparison,
    required this.currency,
  });

  final MonthComparison comparison;
  final NumberFormat currency;

  @override
  Widget build(BuildContext context) {
    final pct = comparison.spentChangePercent;
    if (pct == null) {
      return const SizedBox.shrink();
    }
    final up = pct > 0;
    return Card(
      child: ListTile(
        leading: Icon(
          up ? Icons.trending_up : Icons.trending_down,
          color: up ? AppColors.error : AppColors.success,
        ),
        title: Text(
          up
              ? 'Spending up ${pct.abs().toStringAsFixed(0)}% vs ${comparison.previous.shortLabel}'
              : 'Spending down ${pct.abs().toStringAsFixed(0)}% vs ${comparison.previous.shortLabel}',
        ),
        subtitle: Text(
          '${currency.format(comparison.previous.totalSpent)} → ${currency.format(comparison.current.totalSpent)}',
        ),
      ),
    );
  }
}

class _MonthBalanceChart extends StatelessWidget {
  const _MonthBalanceChart({required this.points});

  final List<BalancePoint> points;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    double maxY = 0;
    final spots = <FlSpot>[];
    final minDate = points.first.timestamp;
    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      if (p.balance > maxY) maxY = p.balance;
      spots.add(FlSpot(
        p.timestamp.difference(minDate).inDays.toDouble(),
        p.balance,
      ));
    }
    return LineChart(
      LineChartData(
        maxY: maxY == 0 ? 100 : maxY * 1.1,
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: AppColors.primary,
            barWidth: 2,
            dotData: const FlDotData(show: false),
          ),
        ],
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => scheme.inverseSurface,
          ),
        ),
      ),
    );
  }
}

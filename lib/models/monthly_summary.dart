import 'package:intl/intl.dart';

/// Aggregated spending/income for a calendar month.
class MonthlySummary {
  const MonthlySummary({
    required this.year,
    required this.month,
    required this.totalSpent,
    required this.totalIncome,
    required this.netSavings,
    required this.transactionCount,
    required this.categoryBreakdown,
    required this.topMerchants,
    this.openingBalance,
    this.closingBalance,
    this.label,
  });

  final int year;
  final int month;
  final double totalSpent;
  final double totalIncome;
  final double netSavings;
  final int transactionCount;
  final Map<String, double> categoryBreakdown;
  final Map<String, double> topMerchants;
  final double? openingBalance;
  final double? closingBalance;
  final String? label;

  String get monthName =>
      label ?? DateFormat('MMMM yyyy').format(DateTime(year, month));

  String get monthKey => label ??
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';

  String get shortLabel =>
      label ?? DateFormat('MMM yyyy').format(DateTime(year, month));
}

/// Month-over-month comparison.
class MonthComparison {
  const MonthComparison({
    required this.spentChangePercent,
    required this.incomeChangePercent,
    required this.savingsChangePercent,
    required this.previous,
    required this.current,
  });

  final double? spentChangePercent;
  final double? incomeChangePercent;
  final double? savingsChangePercent;
  final MonthlySummary previous;
  final MonthlySummary current;
}

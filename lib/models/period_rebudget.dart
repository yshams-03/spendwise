/// User-triggered rebalance: new daily base from remaining income ÷ days left.
class PeriodRebudget {
  const PeriodRebudget({
    required this.periodStart,
    required this.rebalanceDate,
    required this.newBaseLimit,
  });

  final DateTime periodStart;
  final DateTime rebalanceDate;
  final double newBaseLimit;
}

class RebalancePreview {
  const RebalancePreview({
    required this.income,
    required this.spentInPeriod,
    required this.remainingBudget,
    required this.daysRemaining,
    required this.currentBase,
    required this.newBase,
  });

  final double income;
  final double spentInPeriod;
  final double remainingBudget;
  final int daysRemaining;
  final double currentBase;
  final double newBase;
}

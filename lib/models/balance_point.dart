class BalancePoint {
  const BalancePoint({
    required this.timestamp,
    required this.balance,
    this.transactionId,
    this.cardOrAccount,
    this.bankName,
    this.currency,
  });

  final DateTime timestamp;
  final double balance;
  final String? transactionId;
  final String? cardOrAccount;
  final String? bankName;
  final String? currency;
}

enum BalanceTrend { up, down, unchanged, unknown }

class BalanceSummary {
  const BalanceSummary({
    required this.label,
    required this.bankName,
    required this.cardOrAccount,
    required this.balance,
    required this.currency,
    this.lastUpdated,
    this.trend = BalanceTrend.unknown,
    this.previousBalance,
  });

  final String label;
  final String bankName;
  final String cardOrAccount;
  final double balance;
  final String currency;
  final DateTime? lastUpdated;
  final BalanceTrend trend;
  final double? previousBalance;

  static String labelFor(String bankName, String cardOrAccount) =>
      '$bankName ••$cardOrAccount';
}

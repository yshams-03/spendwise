/// User-configured monthly income driving daily spending limits.
class MonthlyIncome {
  const MonthlyIncome({
    required this.amount,
    this.currency = 'EGP',
    this.resetDay = 1,
    required this.setAt,
  });

  final double amount;
  final String currency;
  final int resetDay;
  final DateTime setAt;

  bool get isConfigured => amount > 0;

  MonthlyIncome copyWith({
    double? amount,
    String? currency,
    int? resetDay,
    DateTime? setAt,
  }) {
    return MonthlyIncome(
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      resetDay: resetDay ?? this.resetDay,
      setAt: setAt ?? this.setAt,
    );
  }
}

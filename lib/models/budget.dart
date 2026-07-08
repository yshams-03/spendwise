import 'package:flutter/material.dart';

/// Monthly spending budget for a category.
class Budget {
  const Budget({
    required this.id,
    required this.category,
    required this.monthlyLimit,
    this.currency = 'EGP',
    this.isActive = false,
    this.createdAt,
    this.rolloverEnabled = false,
  });

  final String id;
  final String category;
  final double monthlyLimit;
  final String currency;
  final bool isActive;
  final DateTime? createdAt;
  final bool rolloverEnabled;

  Budget copyWith({
    String? category,
    double? monthlyLimit,
    String? currency,
    bool? isActive,
    DateTime? createdAt,
    bool? rolloverEnabled,
  }) {
    return Budget(
      id: id,
      category: category ?? this.category,
      monthlyLimit: monthlyLimit ?? this.monthlyLimit,
      currency: currency ?? this.currency,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      rolloverEnabled: rolloverEnabled ?? this.rolloverEnabled,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'category': category,
        'monthly_limit': monthlyLimit,
        'currency': currency,
        'is_active': isActive ? 1 : 0,
        'created_at': createdAt?.millisecondsSinceEpoch,
        'rollover_enabled': rolloverEnabled ? 1 : 0,
      };

  factory Budget.fromMap(Map<String, Object?> map) => Budget(
        id: map['id'] as String,
        category: map['category'] as String,
        monthlyLimit: (map['monthly_limit'] as num).toDouble(),
        currency: map['currency'] as String? ?? 'EGP',
        isActive: (map['is_active'] as int? ?? 1) == 1,
        createdAt: map['created_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
        rolloverEnabled: (map['rollover_enabled'] as int? ?? 0) == 1,
      );
}

class BudgetStatus {
  const BudgetStatus({
    required this.category,
    required this.spent,
    required this.limit,
    required this.currency,
    required this.isActive,
    this.baseLimit = 0,
    this.rolloverAmount = 0,
  });

  final String category;
  final double spent;
  final double limit;
  final String currency;
  final bool isActive;
  final double baseLimit;
  final double rolloverAmount;

  double get remaining => limit - spent;
  double get percentage => limit > 0 ? spent / limit : 0;
  bool get isOverBudget => limit > 0 && spent > limit;
  bool get isAtWarning => limit > 0 && percentage >= 0.8 && percentage < 1.0;
}

/// Pre-defined budget categories.
class BudgetCategories {
  BudgetCategories._();

  static const food = 'Food';
  static const transport = 'Transport';
  static const shopping = 'Shopping';
  static const bills = 'Bills';
  static const entertainment = 'Entertainment';
  static const atm = 'ATM / Cash Withdrawal';
  static const transfers = 'Transfers';
  static const other = 'Other';

  static const all = [
    food,
    transport,
    shopping,
    bills,
    entertainment,
    atm,
    transfers,
    other,
  ];

  static IconData iconFor(String category) {
    switch (category) {
      case food:
        return Icons.restaurant_outlined;
      case transport:
        return Icons.directions_car_outlined;
      case shopping:
        return Icons.shopping_bag_outlined;
      case bills:
        return Icons.receipt_long_outlined;
      case entertainment:
        return Icons.movie_outlined;
      case atm:
        return Icons.atm_outlined;
      case transfers:
        return Icons.swap_horiz_outlined;
      default:
        return Icons.more_horiz;
    }
  }

  /// Maps transaction categories to budget categories.
  static String normalizeTransactionCategory(String? category) {
    if (category == null || category.isEmpty) return other;
    if (category == 'Groceries') return food;
    if (category.startsWith('Transfer/')) return transfers;
    if (category == 'Income') return other;
    if (all.contains(category)) return category;
    return other;
  }
}

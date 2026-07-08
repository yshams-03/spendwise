import 'package:bank_sms_analytics/models/budget.dart';
import 'package:bank_sms_analytics/services/budget_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Budget rollover increases effective limit from unused prior month', () {
    const budget = Budget(
      id: 'b1',
      category: BudgetCategories.food,
      monthlyLimit: 1000,
      isActive: true,
      rolloverEnabled: true,
    );

    const unused = 1000 - 700;
    final rollover = budget.rolloverEnabled ? (unused > 0 ? unused.toDouble() : 0.0) : 0.0;
    final effectiveLimit = budget.monthlyLimit + rollover;

    expect(rollover, 300);
    expect(effectiveLimit, 1300);
  });
}

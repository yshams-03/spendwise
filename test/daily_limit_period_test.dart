import 'package:bank_sms_analytics/utils/spending_period.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  DateTime d(int y, int m, int day) => DateTime(y, m, day);

  test('Period for resetDay 5 on July 10: Jul 5 → Aug 4', () {
    final period = SpendingPeriod.forDate(d(2026, 7, 10), 5);
    expect(period.start, d(2026, 7, 5));
    expect(period.end, d(2026, 8, 4));
    expect(period.daysInPeriod, 31);
  });

  test('Period for resetDay 5 on July 3: Jun 5 → Jul 4', () {
    final period = SpendingPeriod.forDate(d(2026, 7, 3), 5);
    expect(period.start, d(2026, 6, 5));
    expect(period.end, d(2026, 7, 4));
    expect(period.daysInPeriod, 30);
  });

  test('Period for resetDay 31 in Feb 2026: Feb 28 → Mar 30', () {
    final period = SpendingPeriod.forDate(d(2026, 2, 28), 31);
    expect(period.start, d(2026, 2, 28));
    expect(period.end, d(2026, 3, 30));
    expect(period.daysInPeriod, 31);
  });

  test('Period crossing year boundary: Dec 31 → Jan 30', () {
    final period = SpendingPeriod.forDate(d(2027, 1, 15), 31);
    expect(period.start, d(2026, 12, 31));
    expect(period.end, d(2027, 1, 30));
    expect(period.daysInPeriod, 31);
  });

  test('Reset day clamps 31 to February length', () {
    expect(SpendingPeriod.effectiveResetDay(2026, 2, 31), 28);
    expect(SpendingPeriod.effectiveResetDay(2024, 2, 31), 29);
    expect(SpendingPeriod.effectiveResetDay(2026, 4, 31), 30);
  });
}

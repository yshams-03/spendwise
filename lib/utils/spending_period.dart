/// A custom spending period bounded by the user's monthly reset day.
class SpendingPeriod {
  SpendingPeriod({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  int get daysInPeriod => end.difference(start).inDays + 1;

  bool contains(DateTime date) {
    final d = _dateOnly(date);
    return !d.isBefore(_dateOnly(start)) && !d.isAfter(_dateOnly(end));
  }

  /// Inclusive calendar dates in this period.
  List<DateTime> get days {
    final result = <DateTime>[];
    var cursor = _dateOnly(start);
    final last = _dateOnly(end);
    while (!cursor.isAfter(last)) {
      result.add(cursor);
      cursor = cursor.add(const Duration(days: 1));
    }
    return result;
  }

  String formatLabel({bool includeYear = true}) {
    final startFmt = includeYear ? 'd MMM yyyy' : 'd MMM';
    final endFmt = 'd MMM yyyy';
    return '${_format(start, startFmt)} → ${_format(end, endFmt)} ($daysInPeriod days)';
  }

  static String _format(DateTime d, String pattern) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    if (pattern == 'd MMM') {
      return '${d.day} ${months[d.month - 1]}';
    }
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  /// Effective reset day for a calendar month (clamps 31 → last day of month).
  static int effectiveResetDay(int year, int month, int resetDay) {
    return resetDay.clamp(1, daysInMonth(year, month));
  }

  static int daysInMonth(int year, int month) =>
      DateTime(year, month + 1, 0).day;

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Whether [date] is the reset day for its calendar month.
  static bool isResetDay(DateTime date, int resetDay) {
    return date.day == effectiveResetDay(date.year, date.month, resetDay);
  }

  /// Period containing [today] for a salary/reset day of month (1–31).
  static SpendingPeriod forDate(DateTime today, int resetDay) {
    final normalized = _dateOnly(today);
    final effectiveTodayReset = effectiveResetDay(
      normalized.year,
      normalized.month,
      resetDay,
    );

    late DateTime periodStart;
    late DateTime periodEnd;

    if (normalized.day >= effectiveTodayReset) {
      periodStart = DateTime(
        normalized.year,
        normalized.month,
        effectiveTodayReset,
      );
      final nextMonth = DateTime(normalized.year, normalized.month + 1, 1);
      final nextResetDay = effectiveResetDay(
        nextMonth.year,
        nextMonth.month,
        resetDay,
      );
      periodEnd = DateTime(nextMonth.year, nextMonth.month, nextResetDay)
          .subtract(const Duration(days: 1));
    } else {
      final prevMonthLastDay = DateTime(normalized.year, normalized.month, 0);
      final prevResetDay = effectiveResetDay(
        prevMonthLastDay.year,
        prevMonthLastDay.month,
        resetDay,
      );
      periodStart = DateTime(
        prevMonthLastDay.year,
        prevMonthLastDay.month,
        prevResetDay,
      );
      periodEnd = DateTime(
        normalized.year,
        normalized.month,
        effectiveTodayReset,
      ).subtract(const Duration(days: 1));
    }

    return SpendingPeriod(start: periodStart, end: periodEnd);
  }
}

/// Computed daily spending allowance for a single calendar day.
class DailyLimit {
  const DailyLimit({
    required this.date,
    required this.baseLimit,
    required this.carriedOver,
    required this.effectiveLimit,
    required this.spent,
    required this.remaining,
    required this.wasNotified,
  });

  final DateTime date;
  final double baseLimit;
  final double carriedOver;
  final double effectiveLimit;
  final double spent;
  final double remaining;
  final bool wasNotified;

  bool get isOverspent => remaining < 0;

  bool get isResetDayFreshStart => carriedOver == 0 && baseLimit > 0;

  DailyLimit copyWith({
    double? baseLimit,
    double? carriedOver,
    double? effectiveLimit,
    double? spent,
    double? remaining,
    bool? wasNotified,
  }) {
    return DailyLimit(
      date: date,
      baseLimit: baseLimit ?? this.baseLimit,
      carriedOver: carriedOver ?? this.carriedOver,
      effectiveLimit: effectiveLimit ?? this.effectiveLimit,
      spent: spent ?? this.spent,
      remaining: remaining ?? this.remaining,
      wasNotified: wasNotified ?? this.wasNotified,
    );
  }

  static String dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Map<String, Object?> toMap() => {
        'date': dateKey(date),
        'base_limit': baseLimit,
        'carried_over': carriedOver,
        'effective_limit': effectiveLimit,
        'spent': spent,
        'remaining': remaining,
        'was_notified': wasNotified ? 1 : 0,
      };

  factory DailyLimit.fromMap(Map<String, Object?> map) {
    final dateStr = map['date'] as String;
    final parts = dateStr.split('-');
    return DailyLimit(
      date: DateTime(
        int.parse(parts[0]),
        int.parse(parts[1]),
        int.parse(parts[2]),
      ),
      baseLimit: (map['base_limit'] as num).toDouble(),
      carriedOver: (map['carried_over'] as num).toDouble(),
      effectiveLimit: (map['effective_limit'] as num).toDouble(),
      spent: (map['spent'] as num).toDouble(),
      remaining: (map['remaining'] as num).toDouble(),
      wasNotified: (map['was_notified'] as int? ?? 0) == 1,
    );
  }
}

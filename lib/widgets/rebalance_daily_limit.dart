import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/period_rebudget.dart';
import '../services/daily_limit_service.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';

/// Confirmation dialog before rebalancing daily base from remaining income.
Future<bool> showRebalanceDailyLimitDialog(
  BuildContext context,
  DailyLimitService service,
) async {
  final preview = await service.previewRebalance();
  if (!context.mounted) return false;

  if (preview == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Cannot rebalance — no income left this period or period has ended.',
        ),
      ),
    );
    return false;
  }

  final currency = NumberFormat.currency(symbol: 'EGP ', decimalDigits: 2);

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Rebalance daily limit?'),
      content: Text(
        'You spent ${currency.format(preview.spentInPeriod)} of '
        '${currency.format(preview.income)} this period.\n\n'
        'Remaining: ${currency.format(preview.remainingBudget)} over '
        '${preview.daysRemaining} days.\n\n'
        'New daily base: ${currency.format(preview.newBase)} '
        '(was ${currency.format(preview.currentBase)}).\n\n'
        'Carryover resets today. Future days use the new base.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Rebalance'),
        ),
      ],
    ),
  );

  if (confirmed != true) return false;

  AppHaptics.mediumTap();
  final limit = await service.rebalanceDailyBase();
  if (!context.mounted) return false;

  if (limit == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Rebalance failed')),
    );
    return false;
  }

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        'Daily base updated to ${currency.format(limit.baseLimit)}',
      ),
    ),
  );
  return true;
}

/// Outlined button to rebalance daily allowance.
class RebalanceDailyLimitButton extends StatelessWidget {
  const RebalanceDailyLimitButton({
    super.key,
    required this.service,
    required this.onRebalanced,
    this.compact = false,
  });

  final DailyLimitService service;
  final VoidCallback onRebalanced;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () async {
        final ok = await showRebalanceDailyLimitDialog(context, service);
        if (ok) onRebalanced();
      },
      icon: const Icon(Icons.refresh, size: 18),
      label: Text(compact ? 'Rebalance' : 'Rebalance daily limit'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.teal,
        side: const BorderSide(color: AppColors.teal),
      ),
    );
  }
}

/// Chip shown when user has rebalanced this period.
class RebalancedChip extends StatelessWidget {
  const RebalancedChip({super.key, required this.rebudget});

  final PeriodRebudget rebudget;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: const Icon(Icons.tune, size: 16, color: AppColors.teal),
      label: const Text('Rebalanced base'),
      visualDensity: VisualDensity.compact,
      backgroundColor: AppColors.teal.withValues(alpha: 0.12),
    );
  }
}

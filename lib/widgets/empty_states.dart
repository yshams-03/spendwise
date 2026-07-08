import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 72, color: theme.colorScheme.primary.withValues(alpha: 0.5)),
            const SizedBox(height: 16),
            Text(title, style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
            if (subtitle != null) ...[
              const SizedBox(height: 8),
              Text(
                subtitle!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            if (action != null) ...[const SizedBox(height: 24), action!],
          ],
        ),
      ),
    );
  }
}

class NoTransactionsEmpty extends StatelessWidget {
  const NoTransactionsEmpty({super.key, this.onAction});

  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return EmptyState(
      icon: Icons.receipt_long_outlined,
      title: l10n.noTransactions,
      subtitle: l10n.syncSms,
      action: onAction == null
          ? null
          : FilledButton(onPressed: onAction, child: Text(l10n.syncSms)),
    );
  }
}

class NoPermissionEmpty extends StatelessWidget {
  const NoPermissionEmpty({
    super.key,
    required this.onOpenSettings,
    required this.onUseSamples,
  });

  final VoidCallback onOpenSettings;
  final VoidCallback onUseSamples;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return EmptyState(
      icon: Icons.sms_failed_outlined,
      title: l10n.noPermission,
      subtitle: l10n.smsRationaleBody,
      action: Column(
        children: [
          FilledButton(onPressed: onOpenSettings, child: Text(l10n.openSettings)),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: onUseSamples, child: Text(l10n.useSampleData)),
        ],
      ),
    );
  }
}

class NoSearchResultsEmpty extends StatelessWidget {
  const NoSearchResultsEmpty({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return EmptyState(
      icon: Icons.search_off,
      title: l10n.noSearchResults,
    );
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../data/sample_messages.dart';
import '../db/database_helper.dart';
import '../l10n/app_localizations.dart';
import '../models/bank_sender.dart';
import '../security/auth_service.dart';
import '../db/bank_sender_repository.dart';
import '../services/budget_service.dart';
import '../services/daily_limit_service.dart';
import '../services/sms_service.dart';
import '../services/sync_preferences.dart';
import '../services/transaction_repository.dart';
import '../test_support/integration_test_hooks.dart';
import '../models/monthly_income.dart';
import '../utils/spending_period.dart';
import '../navigation/app_routes.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../widgets/common_widgets.dart';
import '../widgets/pin_numpad.dart';

import 'budget_setup_screen.dart';
import 'export_screen.dart';
import 'manage_senders_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.smsService,
    required this.repository,
    required this.bankSenderRepository,
    required this.authService,
    required this.onDataChanged,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.onAutoLockChanged,
    required this.budgetService,
    required this.dailyLimitService,
  });

  final SmsService smsService;
  final TransactionRepository repository;
  final BankSenderRepository bankSenderRepository;
  final AuthService authService;
  final VoidCallback onDataChanged;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final ValueChanged<Duration> onAutoLockChanged;
  final BudgetService budgetService;
  final DailyLimitService dailyLimitService;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _syncPrefs = SyncPreferences();
  bool _syncing = false;
  bool _biometric = false;
  bool _biometricSupported = false;
  bool _biometricsEnrolled = false;
  bool _budgetAlerts = true;
  bool _dailySummary = false;
  bool _autoExport = false;
  int _autoLockMinutes = 2;
  SyncMetadata? _syncMeta;
  String? _status;
  List<BankSender> _senders = const [];
  MonthlyIncome? _monthlyIncome;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final senders = await widget.bankSenderRepository.getAllSenders();
    final bio = await widget.authService.isBiometricEnabled();
    final supported = await widget.authService.deviceSupportsBiometric();
    final enrolled = await widget.authService.biometricsEnrolled();
    final lockMin = await _syncPrefs.autoLockMinutes();
    final budgetAlerts = await _syncPrefs.budgetAlertsEnabled();
    final dailySummary = await _syncPrefs.dailySummaryEnabled();
    final autoExport = await _syncPrefs.autoExportMonthly();
    final income = await widget.dailyLimitService.getMonthlyIncome();
    SyncMetadata? meta;
    try {
      meta = await widget.smsService.getSyncMetadata();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _senders = senders;
      _biometric = bio;
      _biometricSupported = supported;
      _biometricsEnrolled = enrolled;
      _autoLockMinutes = lockMin;
      _budgetAlerts = budgetAlerts;
      _dailySummary = dailySummary;
      _autoExport = autoExport;
      _syncMeta = meta;
      _monthlyIncome = income;
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  int get _activeSenderCount => _senders.where((s) => s.isActive).length;

  String get _senderSummary {
    final active = _senders.where((s) => s.isActive).toList();
    if (active.isEmpty) return 'No banks active';
    final names = active.take(2).map((s) => s.displayName).join(', ');
    final extra = active.length > 2 ? ', + ${active.length - 2} more' : '';
    return '$names$extra';
  }

  String _formatLastSync(AppLocalizations l10n) {
    final ts = _syncMeta?.lastSyncTimestamp;
    if (ts == null) return l10n.neverSynced;
    final diff = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(ts),
    );
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) {
      return l10n.minutesAgo(diff.inMinutes);
    }
    if (diff.inDays < 1) return '${diff.inHours} hours ago';
    return '${diff.inDays} days ago';
  }

  Future<void> _showSmsRationale({bool showSampleFallback = false}) async {
    final l10n = AppLocalizations.of(context)!;
    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.smsRationaleTitle),
        content: Text(l10n.smsRationaleBody),
        actions: [
          if (showSampleFallback)
            TextButton(
              onPressed: () {
                Navigator.pop(ctx, false);
                _loadSamples();
              },
              child: Text(l10n.useSampleData),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.confirm)),
        ],
      ),
    );
    if (proceed == true) await _requestAndSync(skipRationale: true);
  }

  Future<void> _requestAndSync({bool skipRationale = false}) async {
    if (await widget.smsService.isPermanentlyDenied()) {
      if (!mounted) return;
      await _showPermissionDenied();
      return;
    }

    if (!skipRationale && await widget.smsService.shouldShowRationale()) {
      await _showSmsRationale(showSampleFallback: true);
      return;
    }

    final state = await widget.smsService.requestPermissionFlow();
    if (state == SyncState.permissionPermanentlyDenied) {
      if (mounted) await _showPermissionDenied();
      return;
    }
    if (state == SyncState.permissionDenied) {
      if (mounted) await _showSmsRationale(showSampleFallback: true);
      return;
    }
    if (state == SyncState.success || await widget.smsService.hasPermission()) {
      final mode = await widget.smsService.recommendedSyncMode();
      await _syncSms(mode: mode);
    }
  }

  Future<void> _showPermissionDenied() async {
    final l10n = AppLocalizations.of(context)!;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.noPermission),
        content: Text(l10n.smsRationaleBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
          FilledButton(
            onPressed: () {
              openAppSettings();
              Navigator.pop(ctx);
            },
            child: Text(l10n.openSettings),
          ),
          OutlinedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _loadSamples();
            },
            child: Text(l10n.useSampleData),
          ),
        ],
      ),
    );
  }

  Future<void> _syncSms({SyncMode mode = SyncMode.incremental}) async {
    setState(() {
      _syncing = true;
      _status = null;
    });

    await _syncPrefs.setSenderFilters(const []);

    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final activeCount = _activeSenderCount;

    showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (ctx) {
        return ListenableBuilder(
          listenable: widget.smsService,
          builder: (ctx, _) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(
                    widget.smsService.progressMessage ??
                        (activeCount > 0
                            ? 'Scanning $activeCount active bank${activeCount == 1 ? '' : 's'}...'
                            : l10n.syncingMessages),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Scanned ${widget.smsService.scannedCount} · '
                    '${l10n.parsedTransactions(widget.smsService.parsedCount)} · '
                    'Saved ${widget.smsService.savedCount}',
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () {
                      widget.smsService.cancelSync();
                      Navigator.pop(ctx);
                    },
                    child: Text(l10n.cancel),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    final result = await widget.smsService.syncInbox(mode: mode);

    if (mounted) Navigator.of(context, rootNavigator: true).pop();

    if (result.ok) {
      await widget.budgetService.checkBudgetAlerts();
      await widget.budgetService.maybeSendDailySummary();
      await widget.dailyLimitService.recalculateToday();
      widget.onDataChanged();
    }

    final meta = await widget.smsService.getSyncMetadata();

    if (!mounted) return;
    setState(() {
      _syncing = false;
      _syncMeta = meta;
      _status = result.ok
          ? 'Scanned ${result.scanned} · parsed ${result.parsed} · saved ${result.saved}'
          : result.error;
    });
    widget.onDataChanged();
  }

  Future<void> _editMonthlyIncome() async {
    final controller = TextEditingController(
      text: _monthlyIncome?.amount.toStringAsFixed(0) ?? '',
    );
    var resetDay = _monthlyIncome?.resetDay ?? 1;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final amount = double.tryParse(controller.text) ?? 0;
          final period = amount > 0
              ? SpendingPeriod.forDate(DateTime.now(), resetDay)
              : null;
          final base = period == null ? 0.0 : amount / period.daysInPeriod;

          return AlertDialog(
            title: const Text('Monthly Income'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Income amount (EGP)',
                      prefixText: 'EGP ',
                    ),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    value: resetDay,
                    decoration: InputDecoration(
                      labelText: 'Resets on day $resetDay of each month',
                    ),
                    items: [
                      for (var d = 1; d <= 31; d++)
                        DropdownMenuItem(value: d, child: Text('Day $d')),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setDialogState(() => resetDay = v);
                    },
                  ),
                  if (resetDay == 31) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Will use the last day of the month for shorter months.',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                  ],
                  if (period != null) ...[
                    const SizedBox(height: 16),
                    Text('Current period: ${period.formatLabel()}'),
                    Text('Daily base limit: EGP ${base.toStringAsFixed(2)}'),
                  ] else
                    const Padding(
                      padding: EdgeInsets.only(top: 16),
                      child: Text('Set income to enable daily limits'),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );

    if (saved != true) {
      controller.dispose();
      return;
    }

    final amount = double.tryParse(controller.text) ?? 0;
    controller.dispose();
    if (amount <= 0) return;

    await widget.dailyLimitService.setMonthlyIncome(
      amount: amount,
      resetDay: resetDay,
    );
    await _loadPrefs();
    widget.onDataChanged();
  }

  Future<void> _loadSamples() async {
    setState(() {
      _syncing = true;
      _status = null;
    });
    final parsed = await widget.smsService.importSamples(sampleBankMessages);
    final meta = await widget.smsService.getSyncMetadata();
    if (!mounted) return;
    setState(() {
      _syncing = false;
      _syncMeta = meta;
      _status = 'Loaded ${parsed.length} sample transactions.';
    });
    await widget.dailyLimitService.recalculateToday();
    widget.onDataChanged();
  }

  Future<void> _resetSync() async {
    await widget.smsService.resetSync();
    await _loadPrefs();
    if (mounted) setState(() => _status = 'Sync reset. Next sync reads bank SMS from the last 12 months.');
  }

  Future<String?> _promptPinDialog({required String title}) async {
    return showDialog<String>(
      context: context,
      builder: (ctx) => _PinEntryDialog(title: title),
    );
  }

  Future<void> _toggleBiometric(bool enable) async {
    final l10n = AppLocalizations.of(context)!;

    if (!enable) {
      await widget.authService.disableBiometric();
      if (mounted) setState(() => _biometric = false);
      return;
    }

    final pin = await _promptPinDialog(title: l10n.verifyPinForBiometric);
    if (pin == null || pin.length != 6) {
      if (mounted) setState(() => _biometric = false);
      return;
    }

    try {
      await widget.authService.enableBiometric(pin);
      if (!mounted) return;
      setState(() => _biometric = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.biometricUnlockEnabled)),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _biometric = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.biometricEnableFailed)),
      );
    }
  }

  Future<void> _changePin() async {
    final l10n = AppLocalizations.of(context)!;
    final current = await _promptPinDialog(title: l10n.currentPin);
    if (current == null || current.length != 6) return;

    final ok = await widget.authService.verifyPinForSensitiveAction(current);
    if (!ok) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.wrongPin)));
      }
      return;
    }

    final newPin = await _promptPinDialog(title: l10n.newPin);
    if (newPin == null || newPin.length != 6) return;
    final confirm = await _promptPinDialog(title: l10n.confirmPin);
    if (confirm != newPin) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.pinMismatch)));
      }
      return;
    }

    try {
      await widget.authService.changePin(current, newPin);
      if (mounted) setState(() => _status = 'PIN changed.');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.wrongPin)));
      }
    }
  }

  Future<void> _deleteAllData() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteAllData),
        content: Text(l10n.reenterPin),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.confirm)),
        ],
      ),
    );
    if (confirmed != true) return;

    final pin = await _promptPinDialog(title: l10n.reenterPin);
    if (pin == null || pin.length != 6) return;

    final ok = await widget.authService.verifyPinForSensitiveAction(pin);
    if (!ok) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.wrongPin)));
      return;
    }

    await widget.authService.wipeAllData();
  }

  Future<void> _openExport() async {
    await AppRoutes.push<void>(
      context,
      ExportScreen(
        repository: widget.repository,
        bankSenderRepository: widget.bankSenderRepository,
        authService: widget.authService,
        onDataChanged: widget.onDataChanged,
      ),
    );
  }

  Future<void> _openBudgetSetup() async {
    final saved = await AppRoutes.push<bool>(
      context,
      BudgetSetupScreen(budgetService: widget.budgetService),
    );
    if (saved == true) widget.onDataChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          const SectionHeader(title: 'Security'),
          Card(
            child: Column(
              children: [
          ListTile(
            minVerticalPadding: AppSpacing.md,
            leading: const Icon(Icons.pin_outlined),
            title: Text(l10n.changePin),
            trailing: const Icon(Icons.chevron_right, color: AppColors.onSurfaceVariant),
            onTap: () {
              AppHaptics.lightTap();
              _changePin();
            },
          ),
          if (!_biometricSupported)
            ListTile(
              leading: const Icon(Icons.fingerprint),
              title: Text(l10n.biometricUnlock),
              subtitle: Text(l10n.biometricNotAvailableOnDevice),
            )
          else if (!_biometricsEnrolled)
            SwitchListTile(
              title: Text(l10n.biometricUnlock),
              subtitle: Text(l10n.biometricNotEnrolled),
              value: false,
              onChanged: null,
            )
          else
            SwitchListTile(
              title: Text(l10n.biometricUnlock),
              value: _biometric,
              onChanged: (v) async {
                AppHaptics.toggle();
                if (v) {
                  setState(() => _biometric = true);
                  await _toggleBiometric(true);
                } else {
                  await _toggleBiometric(false);
                }
              },
            ),
          ListTile(
            minVerticalPadding: AppSpacing.md,
            title: Text(l10n.autoLockAfter),
            trailing: DropdownButton<int>(
              value: _autoLockMinutes,
              items: const [
                DropdownMenuItem(value: 1, child: Text('1 min')),
                DropdownMenuItem(value: 2, child: Text('2 min')),
                DropdownMenuItem(value: 5, child: Text('5 min')),
                DropdownMenuItem(value: 10, child: Text('10 min')),
                DropdownMenuItem(value: 0, child: Text('Never')),
              ],
              onChanged: (v) async {
                if (v == null) return;
                AppHaptics.selection();
                await _syncPrefs.setAutoLockMinutes(v);
                final duration = v == 0 ? Duration.zero : Duration(minutes: v);
                widget.authService.autoLockDuration = duration;
                widget.onAutoLockChanged(duration);
                setState(() => _autoLockMinutes = v);
              },
            ),
          ),
              ],
            ),
          ),
          const SectionHeader(title: 'SMS sync (Android)'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.account_balance_outlined),
              title: const Text('Bank Senders'),
              subtitle: Text(
                '${_activeSenderCount} bank${_activeSenderCount == 1 ? '' : 's'} active\n$_senderSummary',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                AppHaptics.lightTap();
                await AppRoutes.push<void>(
                  context,
                  ManageSendersScreen(
                    repository: widget.bankSenderRepository,
                  ),
                );
                await _loadPrefs();
              },
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            title: Text(l10n.lastSync),
            subtitle: Text(_formatLastSync(l10n)),
          ),
          Text(l10n.smsRationaleBody),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _syncing ? null : _requestAndSync,
            icon: _syncing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.sync),
            label: Text(l10n.syncNow),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _syncing ? null : () => _syncSms(mode: SyncMode.deep),
            icon: const Icon(Icons.history),
            label: Text(l10n.syncFullYear),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _syncing ? null : _resetSync,
            icon: const Icon(Icons.restart_alt),
            label: Text(l10n.resetSync),
          ),
          if (kDebugMode || IntegrationTestHooks.isTestMode) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _syncing ? null : _loadSamples,
              icon: const Icon(Icons.science_outlined),
              label: Text(l10n.useSampleData),
            ),
          ],
          if (_status != null) ...[const SizedBox(height: 12), Text(_status!)],
          const Divider(height: 32),
          Text(l10n.darkMode, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                value: ThemeMode.system,
                label: Text('System'),
                icon: Icon(Icons.brightness_auto, size: 18),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                label: Text('Light'),
                icon: Icon(Icons.light_mode, size: 18),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                label: Text('Dark'),
                icon: Icon(Icons.dark_mode, size: 18),
              ),
            ],
            selected: {widget.themeMode},
            onSelectionChanged: (selected) {
              if (selected.isNotEmpty) {
                widget.onThemeModeChanged(selected.first);
              }
            },
          ),
          const Divider(height: 32),
          Text('Export', style: Theme.of(context).textTheme.titleMedium),
          ListTile(
            leading: const Icon(Icons.upload_outlined),
            title: Text(l10n.exportData),
            subtitle: const Text('CSV / Excel / JSON'),
            onTap: _openExport,
          ),
          SwitchListTile(
            title: const Text('Auto-export monthly'),
            subtitle: const Text('Placeholder — preference saved for a future release'),
            value: _autoExport,
            onChanged: (v) async {
              AppHaptics.toggle();
              await _syncPrefs.setAutoExportMonthly(v);
              setState(() => _autoExport = v);
            },
          ),
          const Divider(height: 32),
          Text('Monthly Income', style: Theme.of(context).textTheme.titleMedium),
          ListTile(
            leading: const Icon(Icons.account_balance_wallet_outlined),
            title: Text(
              _monthlyIncome == null
                  ? 'Set monthly income'
                  : 'EGP ${_monthlyIncome!.amount.toStringAsFixed(0)}',
            ),
            subtitle: Text(
              _monthlyIncome == null
                  ? 'Set income to enable daily limits'
                  : 'Resets on day ${_monthlyIncome!.resetDay} · '
                      '${SpendingPeriod.forDate(DateTime.now(), _monthlyIncome!.resetDay).formatLabel(includeYear: false)}',
            ),
            trailing: const Icon(Icons.edit_outlined),
            onTap: _editMonthlyIncome,
          ),
          if (_monthlyIncome != null)
            ListTile(
              title: const Text('Daily base limit'),
              subtitle: Text(
                'EGP ${(_monthlyIncome!.amount / SpendingPeriod.forDate(DateTime.now(), _monthlyIncome!.resetDay).daysInPeriod).toStringAsFixed(2)}',
              ),
            ),
          const Divider(height: 32),
          Text('Budgets', style: Theme.of(context).textTheme.titleMedium),
          ListTile(
            leading: const Icon(Icons.savings_outlined),
            title: const Text('Manage Budgets'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _openBudgetSetup,
          ),
          SwitchListTile(
            title: const Text('Budget alerts'),
            subtitle: const Text('Notify at 80% and when over budget'),
            value: _budgetAlerts,
            onChanged: (v) async {
              AppHaptics.toggle();
              await _syncPrefs.setBudgetAlertsEnabled(v);
              setState(() => _budgetAlerts = v);
            },
          ),
          SwitchListTile(
            title: const Text('Daily summary'),
            subtitle: const Text('Evening recap of today\'s spending'),
            value: _dailySummary,
            onChanged: (v) async {
              AppHaptics.toggle();
              await _syncPrefs.setDailySummaryEnabled(v);
              setState(() => _dailySummary = v);
            },
          ),
          const Divider(height: 32),
          Text(l10n.dataManagement, style: Theme.of(context).textTheme.titleMedium),
          ListTile(
            title: Text(l10n.deleteAllData),
            subtitle: Text(l10n.reenterPin),
            trailing: const Icon(Icons.delete_outline),
            onTap: _deleteAllData,
          ),
          const Divider(height: 32),
          Text(l10n.about, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(l10n.privacyNote),
          const SizedBox(height: 8),
          Text('${l10n.appTitle} v1.0.0'),
        ],
      ),
    );
  }
}

class _PinEntryDialog extends StatefulWidget {
  const _PinEntryDialog({required this.title});

  final String title;

  @override
  State<_PinEntryDialog> createState() => _PinEntryDialogState();
}

class _PinEntryDialogState extends State<_PinEntryDialog> {
  String _pin = '';

  void _onDigit(String d) {
    if (_pin.length >= 6) return;
    setState(() => _pin += d);
    if (_pin.length == 6) Navigator.pop(context, _pin);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PinDots(length: 6, filled: _pin.length),
            const SizedBox(height: 16),
            SizedBox(
              height: 280,
              child: PinNumpad(
                onDigit: _onDigit,
                onBackspace: () {
                  if (_pin.isEmpty) return;
                  setState(() => _pin = _pin.substring(0, _pin.length - 1));
                },
                onClear: () => setState(() => _pin = ''),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
      ],
    );
  }
}

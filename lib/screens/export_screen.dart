import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db/bank_sender_repository.dart';
import '../l10n/app_localizations.dart';
import '../security/auth_service.dart';
import '../services/export_service.dart';
import '../widgets/pin_numpad.dart';
import '../services/transaction_repository.dart';

enum ExportDateRange { last30Days, thisMonth, lastMonth, custom }

class ExportScreen extends StatefulWidget {
  const ExportScreen({
    super.key,
    required this.repository,
    required this.bankSenderRepository,
    required this.authService,
    required this.onDataChanged,
  });

  final TransactionRepository repository;
  final BankSenderRepository bankSenderRepository;
  final AuthService authService;
  final VoidCallback onDataChanged;

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  final _exportService = ExportService();
  ExportDateRange _range = ExportDateRange.last30Days;
  ExportFormat _format = ExportFormat.csv;
  DateTime? _customStart;
  DateTime? _customEnd;
  Set<String> _selectedBanks = {};
  int _previewCount = 0;
  bool _loadingPreview = true;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _loadBanks();
  }

  Future<void> _loadBanks() async {
    final senders = await widget.bankSenderRepository.getActiveSenders();
    if (!mounted) return;
    setState(() {
      _selectedBanks = senders.map((s) => s.displayName).toSet();
      if (_selectedBanks.isEmpty) {
        _selectedBanks = {'CIB Bank', 'Arabic Bank'};
      }
    });
    await _refreshPreview();
  }

  (DateTime?, DateTime?) _dateBounds() {
    final now = DateTime.now();
    switch (_range) {
      case ExportDateRange.last30Days:
        return (
          DateTime(now.year, now.month, now.day).subtract(const Duration(days: 29)),
          now,
        );
      case ExportDateRange.thisMonth:
        return (DateTime(now.year, now.month), now);
      case ExportDateRange.lastMonth:
        final start = DateTime(now.year, now.month - 1);
        final end = DateTime(now.year, now.month, 0, 23, 59, 59);
        return (start, end);
      case ExportDateRange.custom:
        return (_customStart, _customEnd ?? now);
    }
  }

  Future<void> _refreshPreview() async {
    setState(() => _loadingPreview = true);
    final (from, to) = _dateBounds();
    var txs = await widget.repository.getAll(from: from, to: to);
    if (_selectedBanks.isNotEmpty) {
      txs = txs.where((t) => _selectedBanks.contains(t.bankName)).toList();
    }
    if (!mounted) return;
    setState(() {
      _previewCount = txs.length;
      _loadingPreview = false;
    });
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      initialDateRange: _customStart != null && _customEnd != null
          ? DateTimeRange(start: _customStart!, end: _customEnd!)
          : null,
    );
    if (picked == null) return;
    setState(() {
      _range = ExportDateRange.custom;
      _customStart = picked.start;
      _customEnd = picked.end;
    });
    await _refreshPreview();
  }

  Future<void> _export({bool deleteAfter = false}) async {
    if (_exporting) return;
    setState(() => _exporting = true);

    try {
      if (deleteAfter) {
        final ok = await _confirmPin();
        if (!ok) return;
      }

      final (from, to) = _dateBounds();
      final result = await _exportService.exportTransactions(
        format: _format,
        startDate: from,
        endDate: to,
        bankFilter: _selectedBanks.isEmpty ? null : _selectedBanks.toList(),
      );
      await _exportService.shareExport(result.path);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Export saved. Share or upload?')),
      );

      if (deleteAfter) {
        final wipe = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete all local data?'),
            content: const Text(
              'Your export was saved. This will permanently wipe all transactions from this device.',
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(ctx).colorScheme.error,
                ),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        if (wipe == true) {
          await widget.authService.wipeAllData();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<bool> _confirmPin() async {
    final pin = await showDialog<String>(
      context: context,
      builder: (ctx) => _PinDialog(title: AppLocalizations.of(ctx)!.reenterPin),
    );
    if (pin == null || pin.length != 6) return false;
    return widget.authService.verifyPinForSensitiveAction(pin);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final banks = _selectedBanks.toList()..sort();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.exportData)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Date Range', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<ExportDateRange>(
            segments: const [
              ButtonSegment(value: ExportDateRange.last30Days, label: Text('30 days')),
              ButtonSegment(value: ExportDateRange.thisMonth, label: Text('This month')),
              ButtonSegment(value: ExportDateRange.lastMonth, label: Text('Last month')),
            ],
            selected: {_range == ExportDateRange.custom ? ExportDateRange.last30Days : _range},
            onSelectionChanged: (s) async {
              setState(() => _range = s.first);
              await _refreshPreview();
            },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _pickCustomRange,
            icon: const Icon(Icons.date_range),
            label: Text(
              _range == ExportDateRange.custom && _customStart != null
                  ? '${DateFormat.yMMMd().format(_customStart!)} – ${DateFormat.yMMMd().format(_customEnd!)}'
                  : 'Custom range',
            ),
          ),
          const SizedBox(height: 24),
          Text('Format', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<ExportFormat>(
            segments: const [
              ButtonSegment(value: ExportFormat.csv, label: Text('CSV')),
              ButtonSegment(value: ExportFormat.excel, label: Text('Excel')),
              ButtonSegment(value: ExportFormat.json, label: Text('JSON')),
            ],
            selected: {_format},
            onSelectionChanged: (s) => setState(() => _format = s.first),
          ),
          const SizedBox(height: 24),
          Text('Banks', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final bank in banks)
                FilterChip(
                  label: Text(bank),
                  selected: _selectedBanks.contains(bank),
                  onSelected: (v) async {
                    setState(() {
                      if (v) {
                        _selectedBanks.add(bank);
                      } else {
                        _selectedBanks.remove(bank);
                      }
                    });
                    await _refreshPreview();
                  },
                ),
            ],
          ),
          const SizedBox(height: 24),
          Card(
            child: ListTile(
              leading: const Icon(Icons.preview_outlined),
              title: _loadingPreview
                  ? const Text('Calculating…')
                  : Text('$_previewCount transactions selected'),
              subtitle: const Text('Based on date range and bank filters'),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _exporting || _previewCount == 0 ? null : () => _export(),
            icon: _exporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.upload_file),
            label: Text(l10n.exportData),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _exporting || _previewCount == 0
                ? null
                : () => _export(deleteAfter: true),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Export & Delete Local Data'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
          ),
        ],
      ),
    );
  }
}

class _PinDialog extends StatefulWidget {
  const _PinDialog({required this.title});
  final String title;

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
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
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PinDots(length: 6, filled: _pin.length),
          const SizedBox(height: 16),
          PinNumpad(
            onDigit: _onDigit,
            onBackspace: () {
              if (_pin.isEmpty) return;
              setState(() => _pin = _pin.substring(0, _pin.length - 1));
            },
            onClear: () => setState(() => _pin = ''),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
      ],
    );
  }
}

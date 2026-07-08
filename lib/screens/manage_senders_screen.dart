import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../db/bank_sender_repository.dart';
import '../models/bank_sender.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../widgets/common_widgets.dart';
import '../widgets/shimmer_skeleton.dart';

class ManageSendersScreen extends StatefulWidget {
  const ManageSendersScreen({super.key, required this.repository});

  final BankSenderRepository repository;

  @override
  State<ManageSendersScreen> createState() => _ManageSendersScreenState();
}

class _ManageSendersScreenState extends State<ManageSendersScreen> {
  List<BankSender> _senders = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final senders = await widget.repository.getAllSenders();
    if (!mounted) return;
    setState(() {
      _senders = senders;
      _loading = false;
    });
  }

  Future<void> _toggleActive(BankSender sender, bool active) async {
    AppHaptics.toggle();
    await widget.repository.updateSender(sender.copyWith(isActive: active));
    await _load();
  }

  Future<void> _deleteSender(BankSender sender) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete sender?'),
        content: Text('Remove ${sender.displayName}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.repository.deleteSender(sender.id);
    await _load();
  }

  Future<void> _openEditor({BankSender? existing}) async {
    AppHaptics.lightTap();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (ctx) => _SenderEditorSheet(
        repository: widget.repository,
        existing: existing,
        existingSenders: _senders,
      ),
    );
    if (saved == true) await _load();
  }

  Color _avatarColor(BankSender sender) {
    const palette = [
      AppColors.teal,
      AppColors.tealLight,
      AppColors.amber,
      AppColors.success,
    ];
    return palette[sender.displayName.hashCode.abs() % palette.length];
  }

  Widget _senderTile(BankSender sender) {
    final initial = sender.displayName.isNotEmpty
        ? sender.displayName[0].toUpperCase()
        : '?';
    final avatarColor = _avatarColor(sender);

    final tile = Card(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppShapes.cardRadius),
        onTap: sender.isBuiltIn ? null : () => _openEditor(existing: sender),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: avatarColor.withValues(alpha: 0.15),
                child: Text(
                  initial,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: avatarColor,
                      ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            sender.displayName,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        if (sender.isBuiltIn)
                          Chip(
                            label: Text(
                              'Built-in',
                              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                    fontSize: 11,
                                  ),
                            ),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: EdgeInsets.zero,
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${sender.senderAddress} · ${sender.parserType.shortLabel}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: sender.isActive,
                activeColor: AppColors.teal,
                onChanged: (v) => _toggleActive(sender, v),
              ),
            ],
          ),
        ),
      ),
    );

    if (sender.isBuiltIn) return tile;

    return Dismissible(
      key: ValueKey(sender.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
        decoration: BoxDecoration(
          color: AppColors.error,
          borderRadius: BorderRadius.circular(AppShapes.cardRadius),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.lg),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      confirmDismiss: (_) async {
        await _deleteSender(sender);
        return false;
      },
      child: tile,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Manage Banks')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        backgroundColor: AppColors.teal,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add bank'),
      ),
      body: _loading
          ? ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.md),
              itemCount: 4,
              separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (_, __) => const ShimmerBox(
                width: double.infinity,
                height: 72,
                radius: AppShapes.cardRadius,
              ),
            )
          : _senders.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.account_balance_outlined,
                          size: 48,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'No bank senders configured',
                          style: Theme.of(context).textTheme.headlineMedium,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Tap Add bank to parse SMS from your bank.',
                          style: Theme.of(context).textTheme.bodyMedium,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  color: AppColors.teal,
                  onRefresh: () async {
                    AppHaptics.refreshPop();
                    await _load();
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.only(
                      top: AppSpacing.sm,
                      bottom: 88,
                    ),
                    itemCount: _senders.length,
                    itemBuilder: (context, index) => _senderTile(_senders[index]),
                  ),
                ),
    );
  }
}

class _SenderEditorSheet extends StatefulWidget {
  const _SenderEditorSheet({
    required this.repository,
    this.existing,
    required this.existingSenders,
  });

  final BankSenderRepository repository;
  final BankSender? existing;
  final List<BankSender> existingSenders;

  @override
  State<_SenderEditorSheet> createState() => _SenderEditorSheetState();
}

class _SenderEditorSheetState extends State<_SenderEditorSheet> {
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _regexController = TextEditingController();
  ParserType _parserType = ParserType.autoDetect;
  String? _error;
  bool _saving = false;

  bool get _isValid {
    final name = _nameController.text.trim();
    final address = _addressController.text.trim();
    if (name.isEmpty || address.isEmpty) return false;
    if (_parserType == ParserType.custom && _regexController.text.trim().isEmpty) {
      return false;
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _nameController.text = e.displayName;
      _addressController.text = e.senderAddress;
      _parserType = e.parserType;
      _regexController.text = e.customRegexPattern ?? '';
    }
    for (final c in [_nameController, _addressController, _regexController]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _regexController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final address = _addressController.text.trim();
    final regex = _regexController.text.trim();

    if (name.isEmpty) {
      setState(() => _error = 'Bank name is required');
      return;
    }
    if (address.isEmpty) {
      setState(() => _error = 'Sender address is required');
      return;
    }
    if (_parserType == ParserType.custom) {
      if (regex.isEmpty) {
        setState(() => _error = 'Regex pattern is required');
        return;
      }
      try {
        RegExp(regex);
      } catch (_) {
        setState(() => _error = 'Invalid regex pattern');
        return;
      }
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      if (widget.existing == null) {
        await widget.repository.insertSender(
          BankSender(
            id: const Uuid().v4(),
            displayName: name,
            senderAddress: address,
            parserType: _parserType,
            isActive: true,
            isBuiltIn: false,
            customRegexPattern:
                _parserType == ParserType.custom ? regex : null,
            addedAt: DateTime.now(),
          ),
        );
      } else {
        await widget.repository.updateSender(
          widget.existing!.copyWith(
            displayName: name,
            senderAddress: address,
            parserType: _parserType,
            customRegexPattern:
                _parserType == ParserType.custom ? regex : null,
            clearCustomRegex: _parserType != ParserType.custom,
          ),
        );
      }
      if (mounted) Navigator.pop(context, true);
    } on DuplicateSenderException {
      if (!mounted) return;
      setState(() {
        _error = 'Sender address already exists';
        _saving = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.lg + bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetDragHandle(),
            Text(
              widget.existing == null ? 'Add Bank Sender' : 'Edit Bank Sender',
              style: Theme.of(context).textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Bank Name'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _addressController,
              decoration: const InputDecoration(
                labelText: 'Sender Address',
                hintText: 'e.g., NBE, +2012345',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<ParserType>(
              initialValue: _parserType,
              decoration: const InputDecoration(labelText: 'Parser Type'),
              items: ParserType.values
                  .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                  .toList(),
              onChanged: _saving
                  ? null
                  : (v) {
                      if (v == null) return;
                      setState(() => _parserType = v);
                    },
            ),
            if (_parserType == ParserType.custom) ...[
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _regexController,
                decoration: const InputDecoration(
                  labelText: 'Custom Regex',
                  hintText: 'Enter Dart regex pattern',
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            AnimatedOpacity(
              opacity: _isValid && !_saving ? 1 : 0.5,
              duration: const Duration(milliseconds: 200),
              child: FilledButton(
                onPressed: _isValid && !_saving ? _save : null,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

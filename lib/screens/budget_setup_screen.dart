import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db/budget_repository.dart';
import '../models/budget.dart';
import '../services/budget_service.dart';
import '../widgets/pin_numpad.dart';

class BudgetSetupScreen extends StatefulWidget {
  const BudgetSetupScreen({super.key, required this.budgetService});

  final BudgetService budgetService;

  @override
  State<BudgetSetupScreen> createState() => _BudgetSetupScreenState();
}

class _BudgetSetupScreenState extends State<BudgetSetupScreen> {
  final _repository = BudgetRepository();
  List<Budget> _budgets = [];
  final Map<String, TextEditingController> _limitControllers = {};
  bool _loading = true;
  bool _saving = false;
  final Map<String, double> _lastMonthHints = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _limitControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    await widget.budgetService.ensureSeeded();
    final budgets = await _repository.getAllBudgets();
    final hints = <String, double>{};
    for (final category in BudgetCategories.all) {
      hints[category] =
          await widget.budgetService.lastMonthSpendForCategory(category);
    }
    if (!mounted) return;
    for (final b in budgets) {
      _limitControllers.putIfAbsent(
        b.category,
        () => TextEditingController(
          text: b.monthlyLimit > 0 ? b.monthlyLimit.toStringAsFixed(0) : '',
        ),
      );
    }
    setState(() {
      _budgets = budgets;
      _lastMonthHints
        ..clear()
        ..addAll(hints);
      _loading = false;
    });
  }

  Future<void> _editLimit(Budget budget) async {
    final controller = TextEditingController(
      text: budget.monthlyLimit > 0 ? budget.monthlyLimit.toStringAsFixed(0) : '',
    );
    var input = controller.text;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${budget.category} — Monthly Limit',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Last month: EGP ${(_lastMonthHints[budget.category] ?? 0).toStringAsFixed(0)}',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    input.isEmpty ? '0' : input,
                    style: Theme.of(ctx).textTheme.headlineMedium,
                  ),
                  const Text('EGP'),
                  const SizedBox(height: 16),
                  PinNumpad(
                    onDigit: (d) => setModalState(() => input += d),
                    onBackspace: () {
                      if (input.isEmpty) return;
                      setModalState(() => input = input.substring(0, input.length - 1));
                    },
                    onClear: () => setModalState(() => input = ''),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Done'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (saved == true) {
      _limitControllers[budget.category]?.text = input;
      setState(() {
        final idx = _budgets.indexWhere((b) => b.id == budget.id);
        if (idx >= 0) {
          _budgets[idx] = budget.copyWith(
            monthlyLimit: double.tryParse(input) ?? 0,
            isActive: (double.tryParse(input) ?? 0) > 0,
          );
        }
      });
    }
    controller.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final updated = <Budget>[];
    for (final budget in _budgets) {
      final text = _limitControllers[budget.category]?.text ?? '';
      final limit = double.tryParse(text) ?? 0;
      updated.add(
        budget.copyWith(
          monthlyLimit: limit,
          isActive: limit > 0 && budget.isActive || limit > 0,
          rolloverEnabled: limit > 0 ? budget.rolloverEnabled : false,
        ),
      );
    }
    await _repository.upsertAll(updated);
    if (mounted) {
      setState(() => _saving = false);
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat.currency(symbol: 'EGP ', decimalDigits: 0);

    return Scaffold(
      appBar: AppBar(title: const Text('Manage Budgets')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _saving ? null : _save,
        icon: _saving
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.save),
        label: const Text('Save'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              itemCount: _budgets.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final budget = _budgets[index];
                final hint = _lastMonthHints[budget.category] ?? 0;
                final limitText = _limitControllers[budget.category]?.text ?? '';
                final limit = double.tryParse(limitText) ?? 0;

                return Column(
                  children: [
                    ListTile(
                      leading: Icon(BudgetCategories.iconFor(budget.category)),
                      title: Text(budget.category),
                      subtitle: Text(
                        'Last month: ${currency.format(hint)}'
                        '${limit > 0 ? ' · Limit: ${currency.format(limit)}' : ''}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _editLimit(budget),
                          ),
                          Switch(
                            value: budget.isActive && limit > 0,
                            onChanged: limit > 0
                                ? (v) => setState(() {
                                      final idx =
                                          _budgets.indexWhere((b) => b.id == budget.id);
                                      if (idx >= 0) {
                                        _budgets[idx] = budget.copyWith(isActive: v);
                                      }
                                    })
                                : null,
                          ),
                        ],
                      ),
                      onTap: () => _editLimit(budget),
                    ),
                    if (limit > 0)
                      SwitchListTile(
                        contentPadding: const EdgeInsets.only(left: 72, right: 16),
                        title: const Text('Roll over unused amount'),
                        subtitle: const Text(
                          'Add last month\'s leftover budget to this month',
                        ),
                        value: budget.rolloverEnabled,
                        onChanged: (v) => setState(() {
                          final idx = _budgets.indexWhere((b) => b.id == budget.id);
                          if (idx >= 0) {
                            _budgets[idx] = budget.copyWith(rolloverEnabled: v);
                          }
                        }),
                      ),
                  ],
                );
              },
            ),
    );
  }
}

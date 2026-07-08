import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db/bank_sender_repository.dart';
import '../l10n/app_localizations.dart';
import '../models/bank_sender.dart';
import '../models/budget.dart';
import '../models/transaction.dart';
import '../services/transaction_repository.dart';
import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import '../widgets/common_widgets.dart';
import '../widgets/empty_states.dart';
import '../widgets/shimmer_skeleton.dart';
import 'transaction_detail_sheet.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({
    super.key,
    required this.repository,
    required this.bankSenderRepository,
  });

  final TransactionRepository repository;
  final BankSenderRepository bankSenderRepository;

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen>
    with AutomaticKeepAliveClientMixin {
  static const _pageSize = 50;

  List<BankTransaction> _items = const [];
  List<BankSender> _activeSenders = const [];
  bool _expensesOnly = false;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _offset = 0;
  int _totalCount = 0;
  DateTime? _earliestTx;
  DateTime? _latestTx;
  String _search = '';
  String? _bankFilter;
  String? _categoryFilter;
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadSenders();
    _load(reset: true);
  }

  Future<void> _loadSenders() async {
    final senders = await widget.bankSenderRepository.getActiveSenders();
    if (!mounted) return;
    setState(() => _activeSenders = senders);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _offset = 0;
        _hasMore = true;
      });
    } else {
      setState(() => _loadingMore = true);
    }

    final items = await widget.repository.getAll(
      limit: _pageSize,
      offset: _offset,
      search: _search.isEmpty ? null : _search,
      bankFilter: _bankFilter,
      categoryFilter: _categoryFilter,
    );

    final filtered = _expensesOnly
        ? items.where((t) => t.isExpense).toList()
        : items;

    if (reset) {
      final bounds = await widget.repository.getTransactionDateBounds();
      final total = await widget.repository.countAll();
      if (!mounted) return;
      _totalCount = total;
      _earliestTx = bounds.$1;
      _latestTx = bounds.$2;
    }

    if (!mounted) return;
    setState(() {
      if (reset) {
        _items = filtered;
      } else {
        _items = [..._items, ...filtered];
      }
      _offset += items.length;
      _hasMore = items.length == _pageSize;
      _loading = false;
      _loadingMore = false;
    });
  }

  Future<void> _recategorize(BankTransaction tx) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        children: BudgetCategories.all
            .map((c) => ListTile(title: Text(c), onTap: () => Navigator.pop(ctx, c)))
            .toList(),
      ),
    );
    if (selected == null) return;
    await widget.repository.setCategory(tx.id, selected);
    await _load(reset: true);
  }

  Future<void> _editNote(BankTransaction tx) async {
    final controller = TextEditingController(text: tx.userNote ?? '');
    final saved = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add note'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Lunch with team, client dinner…',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == null) return;
    await widget.repository.setNote(tx.id, saved.trim().isEmpty ? null : saved);
    await _load(reset: true);
  }

  Future<void> _showTransactionActions(BankTransaction tx) async {
    AppHaptics.selection();
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.category_outlined),
              title: const Text('Change category'),
              onTap: () => Navigator.pop(ctx, 'category'),
            ),
            ListTile(
              leading: const Icon(Icons.note_alt_outlined),
              title: Text(tx.userNote == null ? 'Add note' : 'Edit note'),
              onTap: () => Navigator.pop(ctx, 'note'),
            ),
          ],
        ),
      ),
    );
    if (action == 'category') {
      await _recategorize(tx);
    } else if (action == 'note') {
      await _editNote(tx);
    }
  }

  String? _dateRangeLabel() {
    if (_earliestTx == null || _latestTx == null) return null;
    final fmt = DateFormat('MMM yyyy');
    return '${fmt.format(_earliestTx!)} – ${fmt.format(_latestTx!)}';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context)!;
    final chips = _activeSenders.map((s) => s.displayName).toList();
    final rangeLabel = _dateRangeLabel();
    final searchFocused = _searchFocus.hasFocus;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.transactions),
        actions: [
          AppFilterChip(
            label: l10n.debit,
            selected: _expensesOnly,
            onSelected: (v) {
              AppHaptics.toggle();
              setState(() => _expensesOnly = v);
              _load(reset: true);
            },
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_totalCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
              child: Text(
                rangeLabel != null
                    ? '$_totalCount transactions · $rangeLabel'
                    : '$_totalCount transactions',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          if (chips.isNotEmpty)
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: AppFilterChip(
                      label: 'All banks',
                      selected: _bankFilter == null,
                      onSelected: (_) {
                        AppHaptics.selection();
                        setState(() => _bankFilter = null);
                        _load(reset: true);
                      },
                    ),
                  ),
                  for (final bank in chips)
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: AppFilterChip(
                        label: bank,
                        selected: _bankFilter == bank,
                        onSelected: (_) {
                          AppHaptics.selection();
                          setState(() => _bankFilter = bank);
                          _load(reset: true);
                        },
                      ),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Card(
              elevation: searchFocused ? 4 : 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.md),
                side: BorderSide(
                  color: searchFocused ? AppColors.teal : Colors.transparent,
                  width: searchFocused ? 2 : 0,
                ),
              ),
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocus,
                decoration: InputDecoration(
                  hintText: l10n.search,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.md,
                  ),
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: AnimatedOpacity(
                    opacity: _search.isNotEmpty ? 1 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: _search.isEmpty
                          ? null
                          : () {
                              _searchController.clear();
                              setState(() => _search = '');
                              _load(reset: true);
                            },
                    ),
                  ),
                ),
                onChanged: (v) => setState(() => _search = v),
                onSubmitted: (v) {
                  setState(() => _search = v);
                  _load(reset: true);
                },
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const TransactionListSkeleton()
                : _items.isEmpty
                    ? (_search.isNotEmpty
                        ? const NoSearchResultsEmpty()
                        : const NoTransactionsEmpty())
                    : RefreshIndicator(
                        color: AppColors.teal,
                        onRefresh: () async {
                          AppHaptics.refreshPop();
                          await _loadSenders();
                          await _load(reset: true);
                        },
                        child: ListView.separated(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          itemCount: _items.length + (_hasMore ? 1 : 0),
                          separatorBuilder: (_, __) => const Divider(
                            height: 1,
                            indent: 72,
                          ),
                          itemBuilder: (context, index) {
                            if (index == _items.length) {
                              if (!_loadingMore) _load();
                              if (!_hasMore) {
                                return Padding(
                                  padding: const EdgeInsets.all(AppSpacing.lg),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.check_circle_outline,
                                        size: 18,
                                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Text(
                                        "You've reached the end",
                                        style: Theme.of(context).textTheme.bodyMedium,
                                      ),
                                    ],
                                  ),
                                );
                              }
                              return const Padding(
                                padding: EdgeInsets.all(AppSpacing.md),
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: AppColors.teal,
                                  ),
                                ),
                              );
                            }
                            final tx = _items[index];
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                              child: GestureDetector(
                                onLongPress: () => _showTransactionActions(tx),
                                onTap: () {
                                  AppHaptics.lightTap();
                                  showTransactionDetailSheet(
                                    context,
                                    tx,
                                    onCategoryChanged: (id, category) async {
                                      await widget.repository.setCategory(id, category);
                                      await _load(reset: true);
                                    },
                                    onNoteChanged: (id, note) async {
                                      await widget.repository.setNote(id, note);
                                      await _load(reset: true);
                                    },
                                  );
                                },
                                child: TransactionTile(
                                  transaction: tx,
                                  showUnknownBank: !_activeSenders.any(
                                    (s) => s.displayName == tx.bankName,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

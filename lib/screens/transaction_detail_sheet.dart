import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../models/budget.dart';
import '../models/transaction.dart';
import '../services/category_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

void showTransactionDetailSheet(
  BuildContext context,
  BankTransaction tx, {
  Future<void> Function(String transactionId, String category)? onCategoryChanged,
  Future<void> Function(String transactionId, String? note)? onNoteChanged,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: false,
    builder: (ctx) => TransactionDetailSheet(
      transaction: tx,
      onCategoryChanged: onCategoryChanged,
      onNoteChanged: onNoteChanged,
    ),
  );
}



class TransactionDetailSheet extends StatefulWidget {

  const TransactionDetailSheet({

    super.key,

    required this.transaction,

    this.onCategoryChanged,

    this.onNoteChanged,

  });



  final BankTransaction transaction;

  final Future<void> Function(String transactionId, String category)? onCategoryChanged;

  final Future<void> Function(String transactionId, String? note)? onNoteChanged;



  @override

  State<TransactionDetailSheet> createState() => _TransactionDetailSheetState();

}



class _TransactionDetailSheetState extends State<TransactionDetailSheet> {

  bool _showRaw = false;

  late BankTransaction _tx;



  @override

  void initState() {

    super.initState();

    _tx = widget.transaction;

  }



  Future<void> _editNote() async {

    if (widget.onNoteChanged == null) return;

    final controller = TextEditingController(text: _tx.userNote ?? '');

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

    final note = saved.trim().isEmpty ? null : saved.trim();

    await widget.onNoteChanged!(_tx.id, note);

    if (!mounted) return;

    setState(() => _tx = _tx.copyWith(userNote: note));

  }



  @override

  Widget build(BuildContext context) {

    final l10n = AppLocalizations.of(context)!;

    final tx = _tx;

    final fmt = NumberFormat.currency(symbol: 'EGP ', decimalDigits: 2);

    final dateFmt = DateFormat('dd MMM yyyy, HH:mm');

    final when = tx.timestamp ??

        (tx.smsDate == null

            ? null

            : DateTime.fromMillisecondsSinceEpoch(tx.smsDate!));



    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.sm,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetDragHandle(),
            Center(
              child: CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.teal.withValues(alpha: 0.12),
                child: Text(
                  tx.displayTitle.isNotEmpty
                      ? tx.displayTitle[0].toUpperCase()
                      : '?',
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                        color: AppColors.teal,
                      ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              '${tx.isExpense ? '-' : '+'}${fmt.format(tx.amount)}',
              style: Theme.of(context).textTheme.displayMedium?.copyWith(
                    color: tx.isExpense ? AppColors.error : AppColors.success,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              tx.displayTitle,
              style: Theme.of(context).textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            _row(l10n.bank, tx.bankName),

            if (tx.merchant != null) _row(l10n.merchant, tx.merchant!),

            _CategoryRow(

              transaction: tx,

              onChanged: widget.onCategoryChanged,

            ),

            _NoteRow(

              note: tx.userNote,

              onEdit: widget.onNoteChanged == null ? null : _editNote,

            ),

            _row(l10n.type, tx.isExpense ? l10n.debit : l10n.credit),

            if (when != null) _row(l10n.date, dateFmt.format(when)),

            _row(l10n.parsedAt, dateFmt.format(tx.parsedAt)),

            const SizedBox(height: 8),

            _BalanceDetailRow(transaction: tx, formatter: fmt),

            if (tx.reference != null) _row('Reference', tx.reference!),

            const SizedBox(height: 16),

            ExpansionTile(

              title: Text(l10n.rawSms),

              initiallyExpanded: _showRaw,

              onExpansionChanged: (v) => setState(() => _showRaw = v),

              children: [

                Container(

                  width: double.infinity,

                  padding: const EdgeInsets.all(12),

                  decoration: BoxDecoration(

                    color: Theme.of(context).colorScheme.surfaceContainerHighest,

                    borderRadius: BorderRadius.circular(8),

                  ),

                  child: Text(

                    tx.rawMessage,

                    style: Theme.of(context).textTheme.bodySmall,

                  ),

                ),

              ],

            ),

          ],

        ),

      ),

    );

  }



  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
          ),
          Expanded(
            child: Text(value, style: Theme.of(context).textTheme.bodyLarge),
          ),
        ],
      ),
    );
  }

}



class _NoteRow extends StatelessWidget {

  const _NoteRow({required this.note, this.onEdit});



  final String? note;

  final VoidCallback? onEdit;



  @override

  Widget build(BuildContext context) {

    return Padding(

      padding: const EdgeInsets.symmetric(vertical: 6),

      child: Row(

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          const SizedBox(

            width: 100,

            child: Text('Note', style: TextStyle(fontWeight: FontWeight.w600)),

          ),

          Expanded(

            child: Text(

              note ?? 'No note',

              style: note == null

                  ? Theme.of(context).textTheme.bodyMedium?.copyWith(

                        color: Theme.of(context).colorScheme.onSurfaceVariant,

                      )

                  : null,

            ),

          ),

          IconButton(

            icon: const Icon(Icons.edit_outlined, size: 18),

            onPressed: onEdit,

            tooltip: note == null ? 'Add note' : 'Edit note',

          ),

        ],

      ),

    );

  }

}



class _CategoryRow extends StatelessWidget {

  const _CategoryRow({required this.transaction, this.onChanged});



  final BankTransaction transaction;

  final Future<void> Function(String transactionId, String category)? onChanged;



  Future<void> _pickCategory(BuildContext context) async {

    final selected = await showModalBottomSheet<String>(

      context: context,

      builder: (ctx) => Padding(

        padding: const EdgeInsets.all(16),

        child: GridView.count(

          crossAxisCount: 2,

          shrinkWrap: true,

          children: [

            for (final category in BudgetCategories.all)

              ListTile(

                leading: Icon(BudgetCategories.iconFor(category)),

                title: Text(category),

                onTap: () => Navigator.pop(ctx, category),

              ),

          ],

        ),

      ),

    );

    if (selected == null || onChanged == null) return;

    await onChanged!(transaction.id, selected);

    if (context.mounted) Navigator.pop(context);

  }



  @override

  Widget build(BuildContext context) {

    final l10n = AppLocalizations.of(context)!;

    final category = transaction.category ??

        CategoryService().getCategoryForTransaction(transaction);



    return Padding(

      padding: const EdgeInsets.symmetric(vertical: 6),

      child: Row(

        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          SizedBox(

            width: 100,

            child: Text(l10n.category, style: const TextStyle(fontWeight: FontWeight.w600)),

          ),

          Expanded(child: Text(category)),

          IconButton(

            icon: const Icon(Icons.edit_outlined, size: 18),

            onPressed: onChanged == null ? null : () => _pickCategory(context),

            tooltip: 'Change category',

          ),

        ],

      ),

    );

  }

}



class _BalanceDetailRow extends StatelessWidget {

  const _BalanceDetailRow({required this.transaction, required this.formatter});



  final BankTransaction transaction;

  final NumberFormat formatter;



  @override

  Widget build(BuildContext context) {

    final balance = transaction.availableBalance ?? transaction.balanceAfter;

    final currency = transaction.balanceCurrency ?? transaction.currency;



    return Container(
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppShapes.buttonRadius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              'Balance after',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          Expanded(
            child: balance == null
                ? Text(
                    'Balance not provided in SMS',
                    style: Theme.of(context).textTheme.bodyMedium,
                  )
                : Text(
                    NumberFormat.currency(
                      symbol: '${currency == 'EGP' ? 'EGP' : currency} ',
                      decimalDigits: 2,
                    ).format(balance),
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
          ),
        ],
      ),
    );
  }
}


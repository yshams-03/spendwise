import '../models/transaction.dart';
import 'base_parser.dart';

class NbeParser extends BaseBankParser {
  @override
  String get bankId => 'nbe';

  @override
  String get bankName => 'NBE';

  static final _purchaseRe = RegExp(
    r'(?:purchase|charged|debited).*?EGP\s*([\d,]+\.?\d*).*?(?:at|@)\s*([^,\n]+)',
    caseSensitive: false,
  );

  static final _salaryRe = RegExp(
    r'(?:salary|credit).*?EGP\s*([\d,]+\.?\d*)',
    caseSensitive: false,
  );

  static final _transferRe = RegExp(
    r'transfer.*?EGP\s*([\d,]+\.?\d*)',
    caseSensitive: false,
  );

  @override
  BankTransaction? parse(String body, {int? smsDate, String? sender}) {
    if (!RegExp(r'nbe|national bank|البنك الأهلي', caseSensitive: false)
        .hasMatch(body + (sender ?? ''))) {
      return null;
    }

    final purchase = _purchaseRe.firstMatch(body);
    if (purchase != null) {
      return buildTx(
        body: body,
        type: TransactionType.debit,
        amount: parseAmount(purchase.group(1)!),
        isExpense: true,
        smsDate: smsDate,
        merchant: purchase.group(2),
      );
    }

    final salary = _salaryRe.firstMatch(body);
    if (salary != null && body.toLowerCase().contains('salary')) {
      return buildTx(
        body: body,
        type: TransactionType.salaryDeposit,
        amount: parseAmount(salary.group(1)!),
        isExpense: false,
        smsDate: smsDate,
        counterparty: 'Salary',
      );
    }

    final transfer = _transferRe.firstMatch(body);
    if (transfer != null) {
      final isOut = body.toLowerCase().contains('sent') ||
          body.contains('خصم') ||
          body.toLowerCase().contains('debit');
      return buildTx(
        body: body,
        type: isOut ? TransactionType.transferOut : TransactionType.transferIn,
        amount: parseAmount(transfer.group(1)!),
        isExpense: isOut,
        smsDate: smsDate,
        counterparty: 'Transfer',
      );
    }

    return null;
  }
}

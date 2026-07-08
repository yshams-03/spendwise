import '../models/transaction.dart';
import 'base_parser.dart';

class BanqueMisrParser extends BaseBankParser {
  @override
  String get bankId => 'banque_misr';

  @override
  String get bankName => 'Banque Misr';

  static final _purchaseRe = RegExp(
    r'(?:purchase|charged|debited).*?EGP\s*([\d,]+\.?\d*).*?(?:at|@)\s*([^,\n]+)',
    caseSensitive: false,
  );

  static final _transferRe = RegExp(
    r'transfer.*?EGP\s*([\d,]+\.?\d*)',
    caseSensitive: false,
  );

  @override
  BankTransaction? parse(String body, {int? smsDate, String? sender}) {
    if (!RegExp(r'banque misr|بنك مصر|bm', caseSensitive: false)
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

    final transfer = _transferRe.firstMatch(body);
    if (transfer != null) {
      final isOut = body.toLowerCase().contains('sent') || body.contains('خصم');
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

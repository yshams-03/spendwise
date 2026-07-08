import '../models/transaction.dart';
import 'base_parser.dart';

class QnbParser extends BaseBankParser {
  @override
  String get bankId => 'qnb';

  @override
  String get bankName => 'QNB';

  static final _purchaseRe = RegExp(
    r'(?:purchase|transaction).*?EGP\s*([\d,]+\.?\d*).*?(?:at|@)\s*([^,\n]+)',
    caseSensitive: false,
  );

  static final _cashbackRe = RegExp(
    r'cashback.*?EGP\s*([\d,]+\.?\d*)',
    caseSensitive: false,
  );

  @override
  BankTransaction? parse(String body, {int? smsDate, String? sender}) {
    if (!RegExp(r'qnb|qatar national', caseSensitive: false)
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

    final cashback = _cashbackRe.firstMatch(body);
    if (cashback != null) {
      return buildTx(
        body: body,
        type: TransactionType.cashback,
        amount: parseAmount(cashback.group(1)!),
        isExpense: false,
        smsDate: smsDate,
        merchant: 'Cashback',
      );
    }

    return null;
  }
}

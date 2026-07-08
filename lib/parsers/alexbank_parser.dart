import '../models/transaction.dart';
import 'base_parser.dart';

class AlexBankParser extends BaseBankParser {
  @override
  String get bankId => 'alexbank';

  @override
  String get bankName => 'AlexBank';

  static final _purchaseRe = RegExp(
    r'(?:purchase|charged|debited).*?EGP\s*([\d,]+\.?\d*).*?(?:at|@)\s*([^,\n]+)',
    caseSensitive: false,
  );

  @override
  BankTransaction? parse(String body, {int? smsDate, String? sender}) {
    if (!RegExp(r'alex\s*bank|alexbank|بنك الاسكندرية', caseSensitive: false)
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

    return null;
  }
}

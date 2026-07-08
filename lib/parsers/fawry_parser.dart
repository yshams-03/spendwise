import '../models/transaction.dart';
import 'base_parser.dart';

class FawryParser extends BaseBankParser {
  @override
  String get bankId => 'fawry';

  @override
  String get bankName => 'Fawry';

  static final _paymentRe = RegExp(
    r'(?:(?:EGP|جم)\s*([\d,]+\.?\d*)|([\d,]+\.?\d*)\s*(?:EGP|جم))',
    caseSensitive: false,
  );

  @override
  BankTransaction? parse(String body, {int? smsDate, String? sender}) {
    if (!RegExp(r'fawry|فوري', caseSensitive: false)
        .hasMatch(body + (sender ?? ''))) {
      return null;
    }

    final payment = _paymentRe.firstMatch(body);
    if (payment != null) {
      final amountStr = payment.group(1) ?? payment.group(2);
      if (amountStr == null) return null;
      return buildTx(
        body: body,
        type: TransactionType.billPayment,
        amount: parseAmount(amountStr),
        isExpense: true,
        smsDate: smsDate,
        merchant: 'Fawry',
      );
    }

    return null;
  }
}

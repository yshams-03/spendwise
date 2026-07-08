import '../models/transaction.dart';
import 'base_parser.dart';

class VodafoneCashParser extends BaseBankParser {
  @override
  String get bankId => 'vodafone_cash';

  @override
  String get bankName => 'Vodafone Cash';

  static final _debitRe = RegExp(
    r'(?:vodafone cash|فودافون كاش).*?(?:EGP|جم)\s*([\d,]+\.?\d*)',
    caseSensitive: false,
  );

  static final _creditRe = RegExp(
    r'(?:received|credited|استلام).*?(?:EGP|جم)\s*([\d,]+\.?\d*)',
    caseSensitive: false,
  );

  @override
  BankTransaction? parse(String body, {int? smsDate, String? sender}) {
    if (!RegExp(r'vodafone cash|فودافون كاش|vfcash', caseSensitive: false)
        .hasMatch(body + (sender ?? ''))) {
      return null;
    }

    final credit = _creditRe.firstMatch(body);
    if (credit != null) {
      return buildTx(
        body: body,
        type: TransactionType.credit,
        amount: parseAmount(credit.group(1)!),
        isExpense: false,
        smsDate: smsDate,
        merchant: 'Vodafone Cash',
      );
    }

    final debit = _debitRe.firstMatch(body);
    if (debit != null) {
      return buildTx(
        body: body,
        type: TransactionType.debit,
        amount: parseAmount(debit.group(1)!),
        isExpense: true,
        smsDate: smsDate,
        merchant: 'Vodafone Cash',
      );
    }

    return null;
  }
}

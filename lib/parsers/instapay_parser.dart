import '../models/transaction.dart';
import 'base_parser.dart';

class InstaPayParser extends BaseBankParser {
  @override
  String get bankId => 'instapay';

  @override
  String get bankName => 'InstaPay';

  static final _sentRe = RegExp(
    r'(?:instapay|انستاباي).*?(?:sent|تحويل|خصم).*?(?:(?:EGP|جم)\s*([\d,]+\.?\d*)|([\d,]+\.?\d*)\s*(?:EGP|جم))',
    caseSensitive: false,
  );

  static final _receivedRe = RegExp(
    r'(?:instapay|انستاباي).*?(?:received|استلام).*?(?:(?:EGP|جم)\s*([\d,]+\.?\d*)|([\d,]+\.?\d*)\s*(?:EGP|جم))',
    caseSensitive: false,
  );

  @override
  BankTransaction? parse(String body, {int? smsDate, String? sender}) {
    if (!RegExp(r'instapay|انستاباي|ipa', caseSensitive: false)
        .hasMatch(body + (sender ?? ''))) {
      return null;
    }

    final received = _receivedRe.firstMatch(body);
    if (received != null) {
      final amountStr = received.group(1) ?? received.group(2);
      if (amountStr == null) return null;
      return buildTx(
        body: body,
        type: TransactionType.transferIn,
        amount: parseAmount(amountStr),
        isExpense: false,
        smsDate: smsDate,
        counterparty: 'InstaPay',
      );
    }

    final sent = _sentRe.firstMatch(body);
    if (sent != null) {
      final amountStr = sent.group(1) ?? sent.group(2);
      if (amountStr == null) return null;
      return buildTx(
        body: body,
        type: TransactionType.transferOut,
        amount: parseAmount(amountStr),
        isExpense: true,
        smsDate: smsDate,
        counterparty: 'InstaPay',
      );
    }

    return null;
  }
}

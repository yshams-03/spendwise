import '../models/transaction.dart';
import 'base_parser.dart';

/// CIB (19700) — card purchases and IPN transfers.
class CibParser extends BaseBankParser {
  @override
  String get bankId => 'cib';

  @override
  String get bankName => 'CIB';

  static final _purchaseRe = RegExp(
    r'Your Debit Card \*\*(\d{4}) had a Successful transaction of EGP ([\d,]+\.\d{2}) @([^,]+),your available bal\.EGP\s*([\d,]+\.\d{2})',
    caseSensitive: false,
  );

  static final _ipnOutRe = RegExp(
    r'IPN transfer sent with amount of EGP ([\d,]+\.\d{2}) from (\d{4}) on (\d{2}/\d{2}) at (\d{1,2}:\d{2} [AP]M)\. Ref# ([a-f0-9]+)',
    caseSensitive: false,
  );

  static final _onlineRe = RegExp(
    r'online payment.*?EGP\s*([\d,]+\.?\d*).*?@([^,\n]+)',
    caseSensitive: false,
  );

  static final _atmRe = RegExp(
    r'ATM withdrawal.*?EGP\s*([\d,]+\.?\d*).*?card\s*\*+(\d+)',
    caseSensitive: false,
  );

  static final _refundRe = RegExp(
    r'(?:refund|credit).*?EGP\s*([\d,]+\.?\d*).*?@([^,\n]+)',
    caseSensitive: false,
  );

  static final _billRe = RegExp(
    r'bill payment.*?EGP\s*([\d,]+\.?\d*)',
    caseSensitive: false,
  );

  static final _ipnInRe = RegExp(
    r'IPN transfer received.*?EGP\s*([\d,]+\.?\d*)',
    caseSensitive: false,
  );

  @override
  BankTransaction? parse(String body, {int? smsDate, String? sender}) {
    final purchase = _purchaseRe.firstMatch(body);
    if (purchase != null) {
      return buildTx(
        body: body,
        type: TransactionType.debit,
        amount: parseAmount(purchase.group(2)!),
        isExpense: true,
        smsDate: smsDate,
        merchant: purchase.group(3),
        cardOrAccount: purchase.group(1),
        availableBalance: parseAmount(purchase.group(4)!),
        balanceCurrency: 'EGP',
        timestamp: smsDate == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(smsDate),
      );
    }

    final ipn = _ipnOutRe.firstMatch(body);
    if (ipn != null) {
      return buildTx(
        body: body,
        type: TransactionType.transferOut,
        amount: parseAmount(ipn.group(1)!),
        isExpense: true,
        smsDate: smsDate,
        counterparty: 'IPN Transfer',
        reference: ipn.group(5),
        cardOrAccount: ipn.group(2),
        timestamp: parseEnDate(ipn.group(3)!, ipn.group(4)!, smsDate),
      );
    }

    final online = _onlineRe.firstMatch(body);
    if (online != null) {
      return buildTx(
        body: body,
        type: TransactionType.debit,
        amount: parseAmount(online.group(1)!),
        isExpense: true,
        smsDate: smsDate,
        merchant: online.group(2),
        timestamp: smsDate == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(smsDate),
      );
    }

    final atm = _atmRe.firstMatch(body);
    if (atm != null) {
      return buildTx(
        body: body,
        type: TransactionType.atmWithdrawal,
        amount: parseAmount(atm.group(1)!),
        isExpense: true,
        smsDate: smsDate,
        merchant: 'ATM',
        cardLast4: atm.group(2),
      );
    }

    final refund = _refundRe.firstMatch(body);
    if (refund != null) {
      return buildTx(
        body: body,
        type: TransactionType.refund,
        amount: parseAmount(refund.group(1)!),
        isExpense: false,
        smsDate: smsDate,
        merchant: refund.group(2),
      );
    }

    final bill = _billRe.firstMatch(body);
    if (bill != null) {
      return buildTx(
        body: body,
        type: TransactionType.billPayment,
        amount: parseAmount(bill.group(1)!),
        isExpense: true,
        smsDate: smsDate,
        merchant: 'Bill Payment',
      );
    }

    final ipnIn = _ipnInRe.firstMatch(body);
    if (ipnIn != null) {
      return buildTx(
        body: body,
        type: TransactionType.transferIn,
        amount: parseAmount(ipnIn.group(1)!),
        isExpense: false,
        smsDate: smsDate,
        counterparty: 'IPN Transfer',
      );
    }

    return null;
  }
}

/// Backward-compatible alias.
typedef Bank1Parser = CibParser;

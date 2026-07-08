import '../models/transaction.dart';
import '../utils/arabic_numerals.dart';
import 'base_parser.dart';

/// Arabic bank (19623) — debits, instant transfer credits, maintenance rejection.
class Bank2Parser extends BaseBankParser {
  @override
  String get bankId => 'bank_ar';

  @override
  String get bankName => 'Bank2';

  static final _rejectRe = RegExp(
    r'تحديثات على أنظمتنا|سيتم إجراء',
  );

  static final _debitRe = RegExp(
    r'تم خصم (\d+(?:\.\d{2})?) EGP\s+من بطاقة المدفوعة مقدما رقم (\d{4})\s+عند ([^يوم]+) يوم (\d{2}/\d{2}/\d{2})\s+الساعه ([\d:]+)\s+المتاح ([\d,]+\.\d{2})EGP',
  );

  static final _creditRe = RegExp(
    r'تم إضافة تحويل لحظي لبطاقتكم مسبقة الدفع بمبلغ ([\d,]+\.\d{2}) جم من ([^رقم]+) رقم مرجعي (\d+) يوم (\d{2}-\d{2}) الساعة ([\d:]+)',
  );

  @override
  BankTransaction? parse(String body, {int? smsDate, String? sender}) {
    final normalized = normalizeArabicNumerals(body);

    if (_rejectRe.hasMatch(normalized)) {
      return null;
    }

    final debit = _debitRe.firstMatch(normalized);
    if (debit != null) {
      return buildTx(
        body: body,
        type: TransactionType.debit,
        amount: parseAmount(debit.group(1)!),
        isExpense: true,
        smsDate: smsDate,
        merchant: debit.group(3)!.trim(),
        cardOrAccount: debit.group(2),
        availableBalance: parseAmount(debit.group(6)!),
        balanceCurrency: 'EGP',
        timestamp: parseArSlashDate(debit.group(4)!, debit.group(5)!),
      );
    }

    final credit = _creditRe.firstMatch(normalized);
    if (credit != null) {
      return buildTx(
        body: body,
        type: TransactionType.credit,
        amount: parseAmount(credit.group(1)!),
        isExpense: false,
        smsDate: smsDate,
        merchant: credit.group(2)!.trim(),
        reference: credit.group(3),
        timestamp: parseArDashDate(credit.group(4)!, credit.group(5)!, smsDate),
      );
    }

    return null;
  }
}

/// Alias for Arabic bank parser.
typedef ArabicBankParser = Bank2Parser;

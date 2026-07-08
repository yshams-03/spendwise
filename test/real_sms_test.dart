import 'package:bank_sms_analytics/models/transaction.dart';
import 'package:bank_sms_analytics/parsers/bank2_parser.dart';
import 'package:bank_sms_analytics/parsers/cib_parser.dart';
import 'package:bank_sms_analytics/parsers/parser_registry.dart';
import 'package:bank_sms_analytics/security/pin_crypto.dart';
import 'package:flutter_test/flutter_test.dart';

/// The 9 real SMS messages from the user's phone.
const _msg1 =
    'Your Debit Card **2155 had a Successful transaction of EGP 115.00 @ADWY KAMAL MOHAMED,your available bal.EGP4997.46 for lost/stolen card call 19700';
const _msg2 =
    'IPN transfer sent with amount of EGP 20.00 from 5183 on 07/07 at 05:32 PM. Ref# 484bed07. For more details call 19700.';
const _msg3 =
    'Your Debit Card **2155 had a Successful transaction of EGP 332.00 @Talabat,your available bal.EGP5132.96 for lost/stolen card call 19700';
const _msg4 =
    'Your Debit Card **2155 had a Successful transaction of EGP 530.50 @SPINNEYS THE GRAY MALL,your available bal.EGP5464.96 for lost/stolen card call 19700';
const _msg5 =
    'Your Debit Card **2155 had a Successful transaction of EGP 304.49 @Talabat,your available bal.EGP5995.46 for lost/stolen card call 19700';
const _msg6 =
    'تم خصم 153 EGP  من بطاقة المدفوعة مقدما رقم 6956  عند PAYMOB-*Bazar rally    AL  يوم 02/07/26  الساعه ٢٢:٤٤  المتاح 9861.13EGP  للمزيد إتصل ب ١٩٦٢٣';
const _msg7 =
    'تم إضافة تحويل لحظي لبطاقتكم مسبقة الدفع بمبلغ 10000.00 جم من YASSIN AHMED FOUAD SHAMSELDIN MOUSTAFA رقم مرجعي 937478492117 يوم 07-02 الساعة 15:59 للمزيد اتصل بـ 19623';
const _msg8 =
    'تم إضافة تحويل لحظي لبطاقتكم مسبقة الدفع بمبلغ 60.00 جم من YASSIN AHMED FOUAD SHAMSELDIN MOUSTAFA رقم مرجعي 106309771520 يوم 06-29 الساعة 16:24 للمزيد اتصل بـ 19623';
const _msg9 =
    'عميلنا العزيز، سيتم إجراء تحديثات على أنظمتنا يوم السبت 13 يونيو من الساعة 3 صباحًا إلى 8 صباحًا، وخلال هذه الفترة ستتأثر كافة الخدمات المتعلقة ببطاقات الخصم المباشر والبطاقات المدفوعة مقدمًا.';

void main() {
  final cib = CibParser();
  final arabic = Bank2Parser();
  final registry = ParserRegistry();

  const smsReceivedJuly2026 = 1720339200000; // 2026-07-07 approx

  group('Real phone SMS — 9 messages', () {
    test('Message 1: CIB debit - individual merchant', () {
      final tx = cib.parse(_msg1, smsDate: smsReceivedJuly2026);
      expect(tx, isNotNull);
      expect(tx!.type, TransactionType.debit);
      expect(tx.amount, closeTo(115.00, 0.01));
      expect(tx.merchant, 'ADWY KAMAL MOHAMED');
      expect(tx.cardNumber, '2155');
      expect(tx.cardOrAccount, '2155');
      expect(tx.balanceAfter, closeTo(4997.46, 0.01));
      expect(tx.availableBalance, closeTo(4997.46, 0.01));
      expect(tx.balanceCurrency, 'EGP');
      expect(tx.smsHash, isNotEmpty);
      expect(tx.rawSms, _msg1);
      expect(tx.timestamp, isNotNull);
    });

    test('Message 2: CIB IPN transfer out', () {
      final tx = cib.parse(_msg2, smsDate: smsReceivedJuly2026);
      expect(tx, isNotNull);
      expect(tx!.type, TransactionType.transferOut);
      expect(tx.amount, closeTo(20.00, 0.01));
      expect(tx.referenceNumber, '484bed07');
      expect(tx.merchant, isNull);
      expect(tx.counterparty, 'IPN Transfer');
      expect(tx.cardOrAccount, '5183');
      expect(tx.balanceAfter, isNull);
      expect(tx.availableBalance, isNull);
      expect(tx.timestamp!.month, 7);
      expect(tx.timestamp!.day, 7);
      expect(tx.timestamp!.hour, 17);
      expect(tx.timestamp!.minute, 32);
      expect(tx.smsHash, isNotEmpty);
    });

    test('Message 3: CIB debit - Talabat', () {
      final tx = cib.parse(_msg3);
      expect(tx, isNotNull);
      expect(tx!.type, TransactionType.debit);
      expect(tx.amount, closeTo(332.00, 0.01));
      expect(tx.merchant, 'Talabat');
      expect(tx.category, 'Food');
      expect(tx.smsHash, isNotEmpty);
    });

    test('Message 4: CIB debit - Spinneys', () {
      final tx = cib.parse(_msg4);
      expect(tx, isNotNull);
      expect(tx!.type, TransactionType.debit);
      expect(tx.amount, closeTo(530.50, 0.01));
      expect(tx.merchant, 'Spinneys');
      expect(tx.category, 'Groceries');
      expect(tx.smsHash, isNotEmpty);
    });

    test('Message 5: CIB debit - Talabat again', () {
      final tx = cib.parse(_msg5);
      expect(tx, isNotNull);
      expect(tx!.type, TransactionType.debit);
      expect(tx.amount, closeTo(304.49, 0.01));
      expect(tx.merchant, 'Talabat');
      expect(tx.smsHash, isNotEmpty);
    });

    test('Message 6: Arabic debit with Arabic numerals', () {
      final tx = arabic.parse(_msg6);
      expect(tx, isNotNull);
      expect(tx!.type, TransactionType.debit);
      expect(tx.amount, closeTo(153.00, 0.01));
      expect(tx.merchant, 'Bazar Rally');
      expect(tx.category, 'Shopping');
      expect(tx.cardNumber, '6956');
      expect(tx.cardOrAccount, '6956');
      expect(tx.balanceAfter, closeTo(9861.13, 0.01));
      expect(tx.availableBalance, closeTo(9861.13, 0.01));
      expect(tx.timestamp!.day, 2);
      expect(tx.timestamp!.month, 7);
      expect(tx.timestamp!.year, 2026);
      expect(tx.timestamp!.hour, 22);
      expect(tx.timestamp!.minute, 44);
      expect(tx.smsHash, isNotEmpty);
    });

    test('Message 7: Arabic credit - instant transfer in large', () {
      final tx = arabic.parse(_msg7, smsDate: smsReceivedJuly2026);
      expect(tx, isNotNull);
      expect(tx!.type, TransactionType.credit);
      expect(tx.amount, closeTo(10000.00, 0.01));
      expect(tx.merchant, 'Yassin A.F.S. Moustafa');
      expect(tx.category, 'Transfer/Person');
      expect(tx.referenceNumber, '937478492117');
      expect(tx.availableBalance, isNull);
      expect(tx.isExpense, isFalse);
      expect(tx.timestamp!.month, 7);
      expect(tx.timestamp!.day, 2);
      expect(tx.timestamp!.hour, 15);
      expect(tx.timestamp!.minute, 59);
      expect(tx.smsHash, isNotEmpty);
    });

    test('Message 8: Arabic credit - instant transfer in small', () {
      final tx = arabic.parse(_msg8, smsDate: smsReceivedJuly2026);
      expect(tx, isNotNull);
      expect(tx!.type, TransactionType.credit);
      expect(tx.amount, closeTo(60.00, 0.01));
      expect(tx.merchant, 'Yassin A.F.S. Moustafa');
      expect(tx.referenceNumber, '106309771520');
      expect(tx.availableBalance, isNull);
      expect(tx.timestamp!.month, 6);
      expect(tx.timestamp!.day, 29);
      expect(tx.timestamp!.hour, 16);
      expect(tx.timestamp!.minute, 24);
      expect(tx.smsHash, isNotEmpty);
    });

    test('Message 9: System maintenance - should be rejected', () {
      expect(arabic.parse(_msg9), isNull);
      expect(registry.parse(_msg9), isNull);
    });
  });

  test('registry smsHash matches pin_crypto hash', () {
    expect(registry.smsHash(_msg1), hashSmsBody(_msg1));
  });
}

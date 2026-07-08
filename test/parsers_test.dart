import 'package:bank_sms_analytics/data/sample_messages.dart';
import 'package:bank_sms_analytics/models/transaction.dart';
import 'package:bank_sms_analytics/parsers/alexbank_parser.dart';
import 'package:bank_sms_analytics/parsers/bank2_parser.dart';
import 'package:bank_sms_analytics/parsers/banque_misr_parser.dart';
import 'package:bank_sms_analytics/parsers/cib_parser.dart';
import 'package:bank_sms_analytics/parsers/fawry_parser.dart';
import 'package:bank_sms_analytics/parsers/instapay_parser.dart';
import 'package:bank_sms_analytics/parsers/merchant_normalizer.dart';
import 'package:bank_sms_analytics/parsers/nbe_parser.dart';
import 'package:bank_sms_analytics/parsers/parser_registry.dart';
import 'package:bank_sms_analytics/parsers/qnb_parser.dart';
import 'package:bank_sms_analytics/parsers/sender_normalizer.dart';
import 'package:bank_sms_analytics/parsers/vodafone_cash_parser.dart';
import 'package:bank_sms_analytics/security/pin_crypto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final registry = ParserRegistry();
  final cib = CibParser();
  final bank2 = Bank2Parser();

  group('CibParser', () {
    test('parses debit card purchase', () {
      final tx = cib.parse(sampleBankMessages[0]);
      expect(tx, isNotNull);
      expect(tx!.amount, 115.0);
      expect(tx.merchant, 'ADWY KAMAL MOHAMED');
      expect(tx.cardLast4, '2155');
      expect(tx.cardOrAccount, '2155');
      expect(tx.balanceAfter, 4997.46);
      expect(tx.availableBalance, 4997.46);
      expect(tx.balanceCurrency, 'EGP');
      expect(tx.isExpense, isTrue);
      expect(tx.bankName, 'CIB');
      expect(tx.smsHash, isNotEmpty);
    });

    test('parses IPN transfer out', () {
      final tx = cib.parse(sampleBankMessages[1]);
      expect(tx, isNotNull);
      expect(tx!.amount, 20.0);
      expect(tx.type, TransactionType.transferOut);
      expect(tx.reference, '484bed07');
      expect(tx.isExpense, isTrue);
    });

    test('parses Talabat and Spinneys', () {
      final talabat = cib.parse(sampleBankMessages[2]);
      final spinneys = cib.parse(sampleBankMessages[3]);
      expect(talabat!.merchant, 'Talabat');
      expect(spinneys!.merchant, 'Spinneys');
    });

    test('parses ATM withdrawal', () {
      final tx = cib.parse(
        'ATM withdrawal of EGP 500.00 from card **1234 at CIB ATM',
      );
      expect(tx?.type, TransactionType.atmWithdrawal);
      expect(tx?.amount, 500.0);
    });

    test('parses refund', () {
      final tx = cib.parse('Refund credit of EGP 99.00 @Amazon');
      expect(tx?.type, TransactionType.refund);
      expect(tx?.isExpense, isFalse);
    });

    test('parses bill payment', () {
      final tx = cib.parse('Bill payment of EGP 250.00');
      expect(tx?.type, TransactionType.billPayment);
    });

    test('parses online payment', () {
      final tx = cib.parse('Online payment EGP 75.00 @Noon');
      expect(tx?.merchant, 'Noon');
    });
  });

  group('Bank2Parser', () {
    test('parses Arabic debit', () {
      final tx = bank2.parse(sampleBankMessages[5]);
      expect(tx, isNotNull);
      expect(tx!.amount, 153.0);
      expect(tx.cardLast4, '6956');
      expect(tx.cardOrAccount, '6956');
      expect(tx.availableBalance, closeTo(9861.13, 0.01));
      expect(tx.merchant, 'Bazar Rally');
      expect(tx.isExpense, isTrue);
    });

    test('parses Arabic credit transfer', () {
      final tx = bank2.parse(sampleBankMessages[6]);
      expect(tx, isNotNull);
      expect(tx!.amount, 10000.0);
      expect(tx.type, TransactionType.credit);
      expect(tx.isExpense, isFalse);
    });

    test('rejects system maintenance notice', () {
      final tx = bank2.parse(sampleBankMessages[8]);
      expect(tx, isNull);
    });
  });

  group('NbeParser', () {
    final parser = NbeParser();
    test('parses purchase', () {
      final tx = parser.parse(
        'NBE: Your card was charged EGP 320.00 at Carrefour',
        sender: 'NBE',
      );
      expect(tx?.bankName, 'NBE');
      expect(tx?.amount, 320.0);
    });
    test('parses salary', () {
      final tx = parser.parse(
        'NBE salary credit EGP 15000.00',
        sender: 'NBE',
      );
      expect(tx?.type, TransactionType.salaryDeposit);
    });
    test('parses transfer', () {
      final tx = parser.parse(
        'NBE transfer sent EGP 1000.00',
        sender: 'NBE',
      );
      expect(tx?.type, TransactionType.transferOut);
    });
  });

  group('QnbParser', () {
    final parser = QnbParser();
    test('parses purchase', () {
      final tx = parser.parse(
        'QNB purchase EGP 88.00 at Uber',
        sender: 'QNB',
      );
      expect(tx?.merchant, 'Uber');
    });
    test('parses cashback', () {
      final tx = parser.parse('QNB cashback EGP 25.00', sender: 'QNB');
      expect(tx?.type, TransactionType.cashback);
    });
  });

  group('AlexBankParser', () {
    test('parses purchase', () {
      final tx = AlexBankParser().parse(
        'AlexBank purchase EGP 200.00 at KFC',
        sender: 'AlexBank',
      );
      expect(tx?.merchant, 'KFC');
    });
  });

  group('BanqueMisrParser', () {
    test('parses purchase and transfer', () {
      final purchase = BanqueMisrParser().parse(
        'Banque Misr charged EGP 50.00 at Shell',
        sender: 'BM',
      );
      final transfer = BanqueMisrParser().parse(
        'Banque Misr transfer sent EGP 300.00',
        sender: 'Banque Misr',
      );
      expect(purchase?.type, TransactionType.debit);
      expect(transfer?.type, TransactionType.transferOut);
    });
  });

  group('FawryParser', () {
    test('parses payment', () {
      final tx = FawryParser().parse('Fawry payment EGP 120.00', sender: 'Fawry');
      expect(tx?.bankName, 'Fawry');
      expect(tx?.type, TransactionType.billPayment);
    });
    test('parses Arabic Fawry', () {
      final tx = FawryParser().parse('تم دفع 80 جم عبر فوري', sender: 'Fawry');
      expect(tx?.amount, 80.0);
    });
  });

  group('VodafoneCashParser', () {
    test('parses debit and credit', () {
      final debit = VodafoneCashParser().parse(
        'Vodafone Cash EGP 50.00',
        sender: 'Vodafone Cash',
      );
      final credit = VodafoneCashParser().parse(
        'Vodafone Cash received EGP 100.00',
        sender: 'VFCash',
      );
      expect(debit?.isExpense, isTrue);
      expect(credit?.isExpense, isFalse);
    });
  });

  group('InstaPayParser', () {
    test('parses sent and received', () {
      final sent = InstaPayParser().parse(
        'InstaPay transfer sent EGP 500.00',
        sender: 'InstaPay',
      );
      final received = InstaPayParser().parse(
        'InstaPay transfer received EGP 200.00',
        sender: 'IPA',
      );
      expect(sent?.type, TransactionType.transferOut);
      expect(received?.type, TransactionType.transferIn);
    });
    test('parses Arabic InstaPay', () {
      final tx = InstaPayParser().parse(
        'انستاباي تحويل 150 جم',
        sender: 'InstaPay',
      );
      expect(tx?.amount, 150.0);
    });
  });

  group('SenderNormalizer', () {
    test('strips prefixes', () {
      expect(SenderNormalizer.normalize('+2019623'), '19623');
      expect(SenderNormalizer.normalize('00219623'), '19623');
      expect(SenderNormalizer.normalize('+20 19700'), '19700');
      expect(SenderNormalizer.normalize('002-19700'), '19700');
    });

    test('maps bank names', () {
      expect(SenderNormalizer.bankNameForSender('+2019623'), 'Bank2');
      expect(SenderNormalizer.bankNameForSender('19700'), 'CIB');
      expect(SenderNormalizer.bankNameForSender('CIB Bank'), 'CIB');
      expect(SenderNormalizer.bankNameForSender('NBE'), 'NBE');
      expect(SenderNormalizer.bankNameForSender('QNB'), 'QNB');
      expect(SenderNormalizer.bankNameForSender('AlexBank'), 'AlexBank');
      expect(SenderNormalizer.bankNameForSender('BanqueMisr'), 'Banque Misr');
    });

    test('matches filters', () {
      expect(SenderNormalizer.matchesFilter('+2019700', ['19700']), isTrue);
      expect(SenderNormalizer.matchesFilter('CIB', ['cib']), isTrue);
      expect(SenderNormalizer.matchesFilter('Random', ['CIB']), isFalse);
    });
  });

  group('MerchantNormalizer', () {
    test('normalizes known merchants', () {
      expect(normalizeMerchant('TALABAT ORDER'), 'Talabat');
      expect(normalizeMerchant('ستاربكس'), 'Starbucks');
      expect(normalizeMerchant('كارفور'), 'Carrefour');
      expect(normalizeMerchant('هايبر وان'), 'Hyper One');
    });

    test('fuzzy matches close names', () {
      expect(normalizeMerchant('Talabt'), 'Talabat');
      expect(normalizeMerchant('Amazn'), 'Amazon');
    });

    test('assigns categories', () {
      expect(
        spendingCategory('Talabat', TransactionType.debit),
        'Food',
      );
      expect(
        spendingCategory('Uber', TransactionType.debit),
        'Transport',
      );
      expect(
        spendingCategory(null, TransactionType.transferOut),
        'Transfers',
      );
    });
  });

  group('PinCrypto', () {
    test('sms hash is stable', () {
      expect(hashSmsBody('test'), hashSmsBody('test'));
      expect(hashSmsBody('test'), isNot(equals(hashSmsBody('other'))));
    });
  });

  group('ParserRegistry', () {
    test('parses all transaction samples except maintenance', () {
      var count = 0;
      for (final message in sampleBankMessages) {
        final tx = registry.parse(message);
        if (tx != null) {
          count++;
        }
      }
      expect(count, 8);
    });

    test('deduplicates via sms hash', () {
      final a = registry.parse(sampleBankMessages[0]);
      final b = registry.parse(sampleBankMessages[0]);
      expect(a?.smsHash, b?.smsHash);
    });
  });
}

import 'package:bank_sms_analytics/parsers/cib_parser.dart';
import 'package:bank_sms_analytics/parsers/merchant_normalizer.dart';
import 'package:bank_sms_analytics/parsers/sender_normalizer.dart';
import 'package:bank_sms_analytics/security/pin_crypto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SenderNormalizer edge cases', () {
    test('+2019700 maps to CIB', () {
      expect(SenderNormalizer.bankNameForSender('+2019700'), 'CIB');
    });
    test('00219700 maps to CIB', () {
      expect(SenderNormalizer.bankNameForSender('00219700'), 'CIB');
    });
    test('+2019623 maps to Bank2', () {
      expect(SenderNormalizer.bankNameForSender('+2019623'), 'Bank2');
    });
    test('00219623 maps to Bank2', () {
      expect(SenderNormalizer.bankNameForSender('00219623'), 'Bank2');
    });
    test('Arabic-indic digits in sender', () {
      final normalized = SenderNormalizer.normalize('٠١٩٦٢٣');
      expect(normalized, contains('19623'));
    });
    test('CIB Bank name variant', () {
      expect(SenderNormalizer.bankNameForSender('CIB Bank'), 'CIB');
    });
    test('InstaPay alias', () {
      expect(SenderNormalizer.bankNameForSender('IPA'), 'InstaPay');
    });
  });

  group('MerchantNormalizer dictionary coverage', () {
    final merchants = [
      ('AMAZON MARKETPLACE', 'Amazon'),
      ('NOON.COM', 'Noon'),
      ('UBER TRIP', 'Uber'),
      ('CAREEM RIDE', 'Careem'),
      ('MCDONALDS BRANCH', "McDonald's"),
      ('KFC EGYPT', 'KFC'),
      ('SPINNEYS MAADI', 'Spinneys'),
      ('CARREFOUR CITY', 'Carrefour'),
      ('HYPER ONE', 'Hyper One'),
      ('JUMIA ORDER', 'Jumia'),
      ('RABBIT MART', 'Rabbit'),
      ('BREADFAST', 'Breadfast'),
      ('SWVL BUS', 'Swvl'),
      ('SEOUDI MARKET', 'Seoudi'),
      ('CILANTRO CAFE', 'Cilantro'),
      ('COSTA COFFEE', 'Costa Coffee'),
      ('PIZZA HUT', 'Pizza Hut'),
      ('DOMINOS PIZZA', "Domino's"),
      ('BURGER KING', 'Burger King'),
      ('SHELL STATION', 'Shell'),
    ];

    for (final (raw, expected) in merchants) {
      test('normalizes $raw', () {
        expect(normalizeMerchant(raw), expected);
      });
    }
  });

  group('CIB edge cases', () {
    final parser = CibParser();
    test('ignores failed transaction without amount', () {
      expect(parser.parse('Transaction failed at merchant'), isNull);
    });
    test('parses comma-separated amount', () {
      final tx = parser.parse(
        'Your Debit Card **1111 had a Successful transaction of EGP 1,234.50 @Talabat,your available bal.EGP 500.00 for lost/stolen card call 19700',
      );
      expect(tx?.amount, 1234.50);
    });
    test('IPN incoming', () {
      final tx = parser.parse('IPN transfer received EGP 45.00');
      expect(tx?.isExpense, isFalse);
    });
  });

  group('hashSmsBody', () {
    test('trims whitespace', () {
      expect(hashSmsBody('  abc  '), hashSmsBody('abc'));
    });
    test('unique per body', () {
      expect(hashSmsBody('a'), isNot(equals(hashSmsBody('b'))));
    });
  });
}

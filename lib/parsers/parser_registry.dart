import '../models/bank_sender.dart';
import '../models/transaction.dart';
import '../security/pin_crypto.dart';
import '../utils/sender_normalizer.dart';
import 'alexbank_parser.dart';
import 'bank2_parser.dart';
import 'banque_misr_parser.dart';
import 'base_parser.dart';
import 'cib_parser.dart';
import 'fawry_parser.dart';
import 'instapay_parser.dart';
import 'nbe_parser.dart';
import 'qnb_parser.dart';
import 'sender_normalizer.dart';
import 'vodafone_cash_parser.dart';

class ParserRegistry {
  ParserRegistry({List<BaseBankParser>? parsers})
      : _cib = CibParser(),
        _arabic = Bank2Parser(),
        _otherParsers = parsers ??
            [
              NbeParser(),
              QnbParser(),
              AlexBankParser(),
              BanqueMisrParser(),
              FawryParser(),
              VodafoneCashParser(),
              InstaPayParser(),
            ];

  final CibParser _cib;
  final Bank2Parser _arabic;
  final List<BaseBankParser> _otherParsers;

  /// Parse SMS body. Returns null for non-transaction messages (e.g. maintenance).
  /// Each result includes [BankTransaction.smsHash] for DB deduplication.
  BankTransaction? parse(
    String body, {
    int? smsDate,
    String? sender,
  }) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return null;

    final normalizedSender = sender == null ? '' : SenderNormalizer.normalize(sender);
    final bankHint = SenderNormalizer.bankNameForSender(sender);

    BankTransaction? result;

    // Route by shortcode / bank hint.
    if (normalizedSender.contains('19700') ||
        bankHint == 'CIB' ||
        trimmed.contains('19700')) {
      result = _cib.parse(trimmed, smsDate: smsDate, sender: sender);
      if (result != null) return result;
    }

    if (normalizedSender.contains('19623') ||
        bankHint == 'Bank2' ||
        trimmed.contains('19623')) {
      result = _arabic.parse(trimmed, smsDate: smsDate, sender: sender);
      if (result != null) return result;
    }

    // Try hinted parser from other banks.
    if (bankHint != null) {
      for (final parser in _otherParsers) {
        if (parser.bankName == bankHint) {
          result = parser.parse(trimmed, smsDate: smsDate, sender: sender);
          if (result != null) return result;
        }
      }
    }

    // Fallback: CIB, Arabic, then others.
    result = _cib.parse(trimmed, smsDate: smsDate, sender: sender);
    if (result != null) return result;

    result = _arabic.parse(trimmed, smsDate: smsDate, sender: sender);
    if (result != null) return result;

    for (final parser in _otherParsers) {
      result = parser.parse(trimmed, smsDate: smsDate, sender: sender);
      if (result != null) return result;
    }

    return null;
  }

  /// SHA-256 of body — use before DB insert to skip duplicates.
  String smsHash(String body) => hashSmsBody(body);

  bool isBankMessage(String body, {String? sender}) {
    return parse(body, sender: sender) != null;
  }

  /// Parse using a configured [BankSender] parser route.
  BankTransaction? parseForSender(
    String body, {
    required BankSender bankSender,
    int? smsDate,
    String? sender,
  }) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return null;

    BankTransaction? result;
    switch (bankSender.parserType) {
      case ParserType.cib:
        result = _cib.parse(trimmed, smsDate: smsDate, sender: sender);
      case ParserType.arabicBank:
        result = _arabic.parse(trimmed, smsDate: smsDate, sender: sender);
      case ParserType.autoDetect:
        result = _autoDetect(trimmed, smsDate: smsDate, sender: sender);
      case ParserType.custom:
        result = _parseCustom(
          trimmed,
          pattern: bankSender.customRegexPattern,
          displayName: bankSender.displayName,
          smsDate: smsDate,
        );
    }

    if (result == null || result.type == TransactionType.systemNotice) {
      return null;
    }

    final bankLabel = SmsSenderDisplay.labelFromAddress(sender);
    final bankName =
        bankLabel.isNotEmpty ? bankLabel : bankSender.displayName;

    return BankTransaction(
      id: result.id,
      smsHash: result.smsHash,
      bank: bankSender.id,
      bankName: bankName,
      type: result.type,
      amount: result.amount,
      currency: result.currency,
      merchant: result.merchant,
      category: result.category,
      cardLast4: result.cardLast4,
      cardOrAccount: result.cardOrAccount,
      counterparty: result.counterparty,
      reference: result.reference,
      timestamp: result.timestamp,
      balanceAfter: result.balanceAfter,
      availableBalance: result.availableBalance,
      balanceCurrency: result.balanceCurrency,
      rawMessage: result.rawMessage,
      isExpense: result.isExpense,
      smsDate: result.smsDate,
      parsedAt: result.parsedAt,
    );
  }

  BankTransaction? _autoDetect(
    String trimmed, {
    int? smsDate,
    String? sender,
  }) {
    var result = _cib.parse(trimmed, smsDate: smsDate, sender: sender);
    if (result != null) return result;
    result = _arabic.parse(trimmed, smsDate: smsDate, sender: sender);
    if (result != null) return result;
    for (final parser in _otherParsers) {
      result = parser.parse(trimmed, smsDate: smsDate, sender: sender);
      if (result != null) return result;
    }
    return null;
  }

  BankTransaction? _parseCustom(
    String body, {
    required String? pattern,
    required String displayName,
    int? smsDate,
  }) {
    if (pattern == null || pattern.isEmpty) return null;
    try {
      final regex = RegExp(pattern);
      final match = regex.firstMatch(body);
      if (match == null) return null;

      double? amount;
      for (var i = 1; i <= match.groupCount; i++) {
        final group = match.group(i);
        if (group == null) continue;
        final cleaned = group.replaceAll(',', '').trim();
        final parsed = double.tryParse(cleaned);
        if (parsed != null) {
          amount = parsed;
          break;
        }
      }
      if (amount == null) return null;

      final hash = hashSmsBody(body);
      return BankTransaction(
        id: hash,
        smsHash: hash,
        bank: displayName,
        bankName: displayName,
        type: TransactionType.debit,
        amount: amount,
        currency: 'EGP',
        rawMessage: body,
        isExpense: true,
        smsDate: smsDate,
        parsedAt: DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }
}

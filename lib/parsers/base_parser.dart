import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../models/transaction.dart';
import '../security/pin_crypto.dart';
import 'merchant_normalizer.dart';

abstract class BaseBankParser {
  String get bankId;
  String get bankName;

  BankTransaction? parse(String body, {int? smsDate, String? sender});

  BankTransaction buildTx({
    required String body,
    required TransactionType type,
    required double amount,
    required bool isExpense,
    int? smsDate,
    DateTime? timestamp,
    String? merchant,
    String? cardLast4,
    String? cardOrAccount,
    String? counterparty,
    String? reference,
    double? balanceAfter,
    double? availableBalance,
    String? balanceCurrency,
  }) {
    final normalizedMerchant =
        merchant != null ? normalizeMerchant(merchant) : null;
    final category = spendingCategory(normalizedMerchant, type);
    final hash = hashSmsBody(body);
    final now = DateTime.now();
    final card = cardOrAccount ?? cardLast4;
    final balance = availableBalance ?? balanceAfter;

    return BankTransaction(
      id: hash,
      smsHash: hash,
      bank: bankId,
      bankName: bankName,
      type: type,
      amount: amount,
      currency: 'EGP',
      merchant: normalizedMerchant,
      category: category,
      cardLast4: card,
      cardOrAccount: card,
      counterparty: counterparty,
      reference: reference,
      timestamp: timestamp ??
          (smsDate == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(smsDate)),
      balanceAfter: balance,
      availableBalance: balance,
      balanceCurrency: balance != null ? (balanceCurrency ?? 'EGP') : null,
      rawMessage: body,
      isExpense: isExpense,
      smsDate: smsDate,
      parsedAt: now,
    );
  }

  static String hashBody(String body) =>
      sha256.convert(utf8.encode(body.trim())).toString();
}

double parseAmount(String raw) =>
    double.parse(raw.replaceAll(',', '').trim());

DateTime? parseEnDate(String ddMm, String time, int? fallbackMs) {
  final year = fallbackMs == null
      ? DateTime.now().year
      : DateTime.fromMillisecondsSinceEpoch(fallbackMs).year;
  final parts = ddMm.split('/');
  if (parts.length != 2) return null;
  final day = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  if (day == null || month == null) return null;

  final match = RegExp(r'(\d{1,2}):(\d{2})\s*(AM|PM)?', caseSensitive: false)
      .firstMatch(time.trim());
  if (match == null) return null;

  var hour = int.parse(match.group(1)!);
  final minute = int.parse(match.group(2)!);
  final ampm = match.group(3)?.toUpperCase();
  if (ampm == 'PM' && hour < 12) hour += 12;
  if (ampm == 'AM' && hour == 12) hour = 0;

  return DateTime(year, month, day, hour, minute);
}

DateTime? parseArSlashDate(String ddMmYy, String hhMm) {
  final dateParts = ddMmYy.split('/');
  if (dateParts.length != 3) return null;
  final day = int.tryParse(dateParts[0]);
  final month = int.tryParse(dateParts[1]);
  final year = 2000 + (int.tryParse(dateParts[2]) ?? 0);
  final timeParts = hhMm.split(':');
  if (day == null || month == null || timeParts.length != 2) return null;
  final hour = int.tryParse(timeParts[0]);
  final minute = int.tryParse(timeParts[1]);
  if (hour == null || minute == null) return null;
  return DateTime(year, month, day, hour, minute);
}

DateTime? parseArDashDate(String mmDd, String hhMm, int? fallbackMs) {
  final year = fallbackMs == null
      ? DateTime.now().year
      : DateTime.fromMillisecondsSinceEpoch(fallbackMs).year;
  final dateParts = mmDd.split('-');
  if (dateParts.length != 2) return null;
  final month = int.tryParse(dateParts[0]);
  final day = int.tryParse(dateParts[1]);
  final timeParts = hhMm.split(':');
  if (month == null || day == null || timeParts.length != 2) return null;
  final hour = int.tryParse(timeParts[0]);
  final minute = int.tryParse(timeParts[1]);
  if (hour == null || minute == null) return null;
  return DateTime(year, month, day, hour, minute);
}

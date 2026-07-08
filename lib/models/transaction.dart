enum TransactionType {
  debit,
  credit,
  transferOut,
  transferIn,
  atmWithdrawal,
  refund,
  billPayment,
  salaryDeposit,
  cashback,
  systemNotice,
  unknown,
}

/// Spending categories for analytics and budgets.
enum SpendingCategory {
  food,
  transport,
  shopping,
  bills,
  atm,
  transfers,
  income,
  groceries,
  other,
}

extension SpendingCategoryX on SpendingCategory {
  String get label {
    switch (this) {
      case SpendingCategory.food:
        return 'Food';
      case SpendingCategory.transport:
        return 'Transport';
      case SpendingCategory.shopping:
        return 'Shopping';
      case SpendingCategory.bills:
        return 'Bills';
      case SpendingCategory.atm:
        return 'ATM';
      case SpendingCategory.transfers:
        return 'Transfers';
      case SpendingCategory.income:
        return 'Income';
      case SpendingCategory.groceries:
        return 'Groceries';
      case SpendingCategory.other:
        return 'Other';
    }
  }

  static SpendingCategory? fromLabel(String? label) {
    if (label == null) return null;
    for (final c in SpendingCategory.values) {
      if (c.label == label) return c;
    }
    return null;
  }
}

class BankTransaction {
  const BankTransaction({
    required this.id,
    required this.smsHash,
    required this.bank,
    required this.bankName,
    required this.type,
    required this.amount,
    required this.currency,
    required this.rawMessage,
    required this.isExpense,
    required this.parsedAt,
    this.merchant,
    this.category,
    this.cardLast4,
    this.counterparty,
    this.reference,
    this.timestamp,
    this.balanceAfter,
    this.availableBalance,
    this.balanceCurrency,
    this.cardOrAccount,
    this.smsDate,
    this.userNote,
  });

  final String id;
  final String smsHash;
  final String bank;
  final String bankName;
  final TransactionType type;
  final double amount;
  final String currency;
  final String? merchant;
  final String? category;
  final String? cardLast4;
  final String? counterparty;
  final String? reference;
  final DateTime? timestamp;
  final double? balanceAfter;
  final double? availableBalance;
  final String? balanceCurrency;
  final String? cardOrAccount;
  final String rawMessage;
  final bool isExpense;
  final int? smsDate;
  final DateTime parsedAt;
  final String? userNote;

  /// Masked card number (e.g. "2155").
  String? get cardNumber => cardOrAccount ?? cardLast4;

  /// Transfer reference number when present.
  String? get referenceNumber => reference;

  /// Original SMS body.
  String get rawSms => rawMessage;

  String get displayTitle {
    if (merchant != null && merchant!.isNotEmpty) return merchant!;
    if (counterparty != null && counterparty!.isNotEmpty) return counterparty!;
    switch (type) {
      case TransactionType.transferOut:
        return 'Transfer sent';
      case TransactionType.transferIn:
        return 'Transfer received';
      case TransactionType.atmWithdrawal:
        return 'ATM withdrawal';
      case TransactionType.refund:
        return 'Refund';
      case TransactionType.billPayment:
        return 'Bill payment';
      case TransactionType.salaryDeposit:
        return 'Salary deposit';
      case TransactionType.cashback:
        return 'Cashback';
      case TransactionType.debit:
      case TransactionType.credit:
        return 'Card purchase';
      default:
        return 'Transaction';
    }
  }

  String get creditDebitLabel => isExpense ? 'debit' : 'credit';

  BankTransaction copyWith({
    String? category,
    TransactionType? type,
    bool? isExpense,
    String? userNote,
  }) {
    return BankTransaction(
      id: id,
      smsHash: smsHash,
      bank: bank,
      bankName: bankName,
      type: type ?? this.type,
      amount: amount,
      currency: currency,
      merchant: merchant,
      category: category ?? this.category,
      cardLast4: cardLast4,
      counterparty: counterparty,
      reference: reference,
      timestamp: timestamp,
      balanceAfter: balanceAfter,
      availableBalance: availableBalance,
      balanceCurrency: balanceCurrency,
      cardOrAccount: cardOrAccount,
      rawMessage: rawMessage,
      isExpense: isExpense ?? this.isExpense,
      smsDate: smsDate,
      parsedAt: parsedAt,
      userNote: userNote ?? this.userNote,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'sms_hash': smsHash,
        'bank': bank,
        'bank_name': bankName,
        'type': type.name,
        'amount': amount,
        'currency': currency,
        'merchant': merchant,
        'category': category,
        'card_last4': cardLast4,
        'counterparty': counterparty,
        'reference': reference,
        'timestamp': timestamp?.millisecondsSinceEpoch,
        'balance_after': balanceAfter ?? availableBalance,
        'available_balance': availableBalance ?? balanceAfter,
        'balance_currency': balanceCurrency,
        'card_or_account': cardOrAccount ?? cardLast4,
        'raw_message': rawMessage,
        'is_expense': isExpense ? 1 : 0,
        'sms_date': smsDate,
        'parsed_at': parsedAt.millisecondsSinceEpoch,
        'user_note': userNote,
      };

  factory BankTransaction.fromMap(Map<String, Object?> map) {
    return BankTransaction(
      id: map['id'] as String,
      smsHash: map['sms_hash'] as String? ?? map['id'] as String,
      bank: map['bank'] as String,
      bankName: map['bank_name'] as String? ?? map['bank'] as String,
      type: TransactionType.values.byName(map['type'] as String),
      amount: (map['amount'] as num).toDouble(),
      currency: map['currency'] as String,
      merchant: map['merchant'] as String?,
      category: map['category'] as String?,
      cardLast4: map['card_last4'] as String?,
      counterparty: map['counterparty'] as String?,
      reference: map['reference'] as String?,
      timestamp: map['timestamp'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int),
      balanceAfter: _readBalance(map, 'balance_after'),
      availableBalance: _readBalance(map, 'available_balance') ??
          _readBalance(map, 'balance_after'),
      balanceCurrency: map['balance_currency'] as String?,
      cardOrAccount: map['card_or_account'] as String? ?? map['card_last4'] as String?,
      rawMessage: map['raw_message'] as String,
      isExpense: (map['is_expense'] as int) == 1,
      smsDate: map['sms_date'] as int?,
      parsedAt: map['parsed_at'] == null
          ? DateTime.now()
          : DateTime.fromMillisecondsSinceEpoch(map['parsed_at'] as int),
      userNote: map['user_note'] as String?,
    );
  }

  static double? _readBalance(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value == null) return null;
    return (value as num).toDouble();
  }
}

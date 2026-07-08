enum ParserType {
  cib,
  arabicBank,
  autoDetect,
  custom;

  String get label {
    switch (this) {
      case ParserType.cib:
        return 'CIB Format (English)';
      case ParserType.arabicBank:
        return 'Arabic Bank Format';
      case ParserType.autoDetect:
        return 'Auto-detect';
      case ParserType.custom:
        return 'Custom Regex';
    }
  }

  String get shortLabel {
    switch (this) {
      case ParserType.cib:
        return 'CIB Parser';
      case ParserType.arabicBank:
        return 'Arabic Parser';
      case ParserType.autoDetect:
        return 'Auto-detect';
      case ParserType.custom:
        return 'Custom Regex';
    }
  }

  static ParserType fromDb(String value) =>
      ParserType.values.byName(value);
}

class BankSender {
  const BankSender({
    required this.id,
    required this.displayName,
    required this.senderAddress,
    required this.parserType,
    this.isActive = true,
    required this.isBuiltIn,
    this.customRegexPattern,
    this.addedAt,
  });

  final String id;
  final String displayName;
  final String senderAddress;
  final ParserType parserType;
  final bool isActive;
  final bool isBuiltIn;
  final String? customRegexPattern;
  final DateTime? addedAt;

  BankSender copyWith({
    String? id,
    String? displayName,
    String? senderAddress,
    ParserType? parserType,
    bool? isActive,
    bool? isBuiltIn,
    String? customRegexPattern,
    DateTime? addedAt,
    bool clearCustomRegex = false,
  }) {
    return BankSender(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      senderAddress: senderAddress ?? this.senderAddress,
      parserType: parserType ?? this.parserType,
      isActive: isActive ?? this.isActive,
      isBuiltIn: isBuiltIn ?? this.isBuiltIn,
      customRegexPattern: clearCustomRegex
          ? null
          : (customRegexPattern ?? this.customRegexPattern),
      addedAt: addedAt ?? this.addedAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'display_name': displayName,
        'sender_address': senderAddress,
        'parser_type': parserType.name,
        'is_active': isActive ? 1 : 0,
        'is_built_in': isBuiltIn ? 1 : 0,
        'custom_regex_pattern': customRegexPattern,
        'added_at': addedAt?.millisecondsSinceEpoch,
      };

  factory BankSender.fromMap(Map<String, Object?> map) => BankSender(
        id: map['id'] as String,
        displayName: map['display_name'] as String,
        senderAddress: map['sender_address'] as String,
        parserType: ParserType.fromDb(map['parser_type'] as String),
        isActive: (map['is_active'] as int) == 1,
        isBuiltIn: (map['is_built_in'] as int) == 1,
        customRegexPattern: map['custom_regex_pattern'] as String?,
        addedAt: map['added_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(map['added_at'] as int),
      );

  static List<BankSender> builtInDefaults() => [
        const BankSender(
          id: '19700',
          displayName: 'CIB Bank',
          senderAddress: '19700',
          parserType: ParserType.cib,
          isActive: true,
          isBuiltIn: true,
        ),
        const BankSender(
          id: '19623',
          displayName: 'Arabic Bank',
          senderAddress: '19623',
          parserType: ParserType.arabicBank,
          isActive: true,
          isBuiltIn: true,
        ),
      ];
}

class DuplicateSenderException implements Exception {
  DuplicateSenderException(this.address);
  final String address;

  @override
  String toString() => 'Sender address already exists: $address';
}

import 'dart:math';

import '../models/transaction.dart';

/// Merchant dictionary + fuzzy matching for Egyptian merchants.
class MerchantNormalizer {
  static final _dictionary = <String, String>{
  // English
    'amazon': 'Amazon',
    'noon': 'Noon',
    'talabat': 'Talabat',
    'uber': 'Uber',
    'careem': 'Careem',
    'mcdonald': "McDonald's",
    'mcdonalds': "McDonald's",
    'kfc': 'KFC',
    'spinneys': 'Spinneys',
    'carrefour': 'Carrefour',
    'hyperone': 'Hyper One',
    'hyper one': 'Hyper One',
    'paymob': 'Paymob',
    'starbucks': 'Starbucks',
    'adwy kamal': 'Adwy Kamal Mohamed',
    'bazaar': 'Bazaar',
    'netflix': 'Netflix',
    'spotify': 'Spotify',
    'apple': 'Apple',
    'google': 'Google',
    'microsoft': 'Microsoft',
    'shein': 'SHEIN',
    'jumia': 'Jumia',
    'rabbit': 'Rabbit',
    'breadfast': 'Breadfast',
    'elmenus': 'elmenus',
    'otlob': 'Otlob',
    'swvl': 'Swvl',
    'indrive': 'inDrive',
    'didi': 'DiDi',
    'metro': 'Metro Market',
    'seoudi': 'Seoudi',
    'kazyon': 'Kazyon',
    'oscar': 'Oscar',
    'cilantro': 'Cilantro',
    'costa': 'Costa Coffee',
    'dunkin': 'Dunkin',
    'pizza hut': 'Pizza Hut',
    'dominos': "Domino's",
    'hardees': "Hardee's",
    'burger king': 'Burger King',
    'subway': 'Subway',
    'freshii': 'Freshii',
    'gourmet': 'Gourmet Egypt',
    'fauda': 'Fawry',
    'fawry': 'Fawry',
    'vodafone': 'Vodafone',
    'etisalat': 'e&',
    'orange': 'Orange',
    'we': 'WE',
    'instapay': 'InstaPay',
    'vodafone cash': 'Vodafone Cash',
    'cib': 'CIB',
    'nbe': 'NBE',
    'qnb': 'QNB',
    'alexbank': 'AlexBank',
    'banque misr': 'Banque Misr',
    'shell': 'Shell',
    'total': 'Total',
    'mobil': 'Mobil',
    'uber eats': 'Uber Eats',
    'talabat mart': 'Talabat Mart',
    // Arabic
    'ستاربكس': 'Starbucks',
    'كارفور': 'Carrefour',
    'هايبر وان': 'Hyper One',
    'هايبر': 'Hyper One',
    'مكدونالدز': "McDonald's",
    'كنتاكي': 'KFC',
    'طلبات': 'Talabat',
    'أمازون': 'Amazon',
    'نون': 'Noon',
    'أوبر': 'Uber',
    'كريم': 'Careem',
    'سبينيس': 'Spinneys',
    'فوري': 'Fawry',
    'فودافون': 'Vodafone',
    'اتصالات': 'e&',
    'اورانج': 'Orange',
    'انستاباي': 'InstaPay',
    'بيزا هت': 'Pizza Hut',
    'دومينوز': "Domino's",
    'سعودي': 'Seoudi',
    'كازيون': 'Kazyon',
    'سيلندر': 'Cilantro',
    'كوستا': 'Costa Coffee',
    'دانكن': 'Dunkin',
    'برجر كينج': 'Burger King',
    'صب واي': 'Subway',
    'جوميا': 'Jumia',
    'رابت': 'Rabbit',
    'بريدفاست': 'Breadfast',
    'سويفل': 'Swvl',
    'ميترو': 'Metro Market',
    'أوسكار': 'Oscar',
    'جورميه': 'Gourmet Egypt',
    'شين': 'SHEIN',
    'نتفليكس': 'Netflix',
    'سبوتيفاي': 'Spotify',
    'ابل': 'Apple',
    'جوجل': 'Google',
    'مايكروسوفت': 'Microsoft',
    'اين درايف': 'inDrive',
    'ديدي': 'DiDi',
    'ايتس': 'Uber Eats',
    'المطاعم': 'Restaurant',
    'مطعم': 'Restaurant',
    'صيدلية': 'Pharmacy',
    'صيدليه': 'Pharmacy',
    'بنزين': 'Fuel',
    'محطة': 'Fuel Station',
    'سوق': 'Market',
    'بقالة': 'Grocery',
    'خضار': 'Grocery',
    'فاكهة': 'Grocery',
    'مخبز': 'Bakery',
    'حلاق': 'Barber',
    'صالون': 'Salon',
    'نادي': 'Gym',
    'جيم': 'Gym',
    'سينما': 'Cinema',
    'مول': 'Mall',
    'مستشفى': 'Hospital',
    'عيادة': 'Clinic',
    'مدرسة': 'School',
    'جامعة': 'University',
    'فندق': 'Hotel',
    'سفر': 'Travel',
    'طيران': 'Airline',
    'مصر للطيران': 'EgyptAir',
    'اتوبيس': 'Transport',
    'مواصلات': 'Transport',
    'تاكسي': 'Taxi',
    'موقف': 'Parking',
    'بارك': 'Parking',
  };

  static String normalize(String raw) {
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return trimmed;

    // Strip Paymob gateway prefix and trailing location noise.
    trimmed = trimmed.replaceAll(RegExp(r'PAYMOB-\*?\s*', caseSensitive: false), '');
    trimmed = trimmed.replaceAll(RegExp(r'\s+THE GRAY MALL\s*$', caseSensitive: false), '');
    trimmed = trimmed.replaceAll(RegExp(r'\s+AL\s*$', caseSensitive: false), '');
    trimmed = trimmed.replaceAll(RegExp(r'\s+'), ' ').trim();

    final upper = trimmed.toUpperCase();

    // Exact mappings from real SMS samples.
    if (upper.contains('ADWY KAMAL')) return 'ADWY KAMAL MOHAMED';
    if (upper.contains('YASSIN AHMED FOUAD')) return 'Yassin A.F.S. Moustafa';
    if (upper.contains('BAZAR RALLY') || upper.contains('BAZAAR RALLY')) {
      return 'Bazar Rally';
    }
    if (upper == 'TALABAT' || upper.startsWith('TALABAT')) return 'Talabat';
    if (upper.contains('SPINNEYS')) return 'Spinneys';

    final lower = trimmed.toLowerCase();

    // Exact / contains dictionary match.
    for (final entry in _dictionary.entries) {
      if (lower == entry.key || lower.contains(entry.key)) {
        return entry.value;
      }
    }

    // Fuzzy match against dictionary keys.
    String? best;
    var bestDistance = 3;
    for (final key in _dictionary.keys) {
      if (key.length < 4) continue;
      final d = _levenshtein(lower, key);
      if (d <= 2 && d < bestDistance) {
        bestDistance = d;
        best = _dictionary[key];
      }
    }
    if (best != null) return best;

    if (trimmed.length > 30) return _abbreviatePersonName(trimmed);

    return trimmed;
  }

  static String _abbreviatePersonName(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length <= 2) {
      return parts.map(_capitalizeWord).join(' ');
    }
    final first = _capitalizeWord(parts.first);
    final last = _capitalizeWord(parts.last);
    final middles = parts.sublist(1, parts.length - 1);
    final initials = middles.map((p) => p[0].toUpperCase()).join('.');
    return '$first $initials. $last';
  }

  static String _capitalizeWord(String word) {
    if (word.isEmpty) return word;
    return word[0].toUpperCase() + word.substring(1).toLowerCase();
  }

  static String spendingCategory(String? merchant, TransactionType type) {
    if (type == TransactionType.transferOut) return 'Transfers';
    if (type == TransactionType.credit) {
      if (merchant == 'ADWY KAMAL MOHAMED') return 'Transfer/Individual';
      if (merchant == 'Yassin A.F.S. Moustafa') return 'Transfer/Person';
      return 'Income';
    }
    if (type == TransactionType.transferIn ||
        type == TransactionType.salaryDeposit) {
      return SpendingCategory.income.label;
    }
    if (type == TransactionType.atmWithdrawal) return SpendingCategory.atm.label;
    if (type == TransactionType.billPayment) return SpendingCategory.bills.label;

    if (merchant == null) return SpendingCategory.other.label;

    if (merchant == 'ADWY KAMAL MOHAMED') return 'Transfer/Individual';
    if (merchant == 'Yassin A.F.S. Moustafa') return 'Transfer/Person';
    if (merchant == 'Bazar Rally') return 'Shopping';

    final upper = merchant.toUpperCase();
    const food = [
      'TALABAT', 'MCDONALD', 'KFC', 'RESTAURANT', 'STARBUCKS', 'COSTA',
      'DUNKIN', 'PIZZA', 'DOMINO', 'HARDEE', 'BURGER', 'SUBWAY', 'FRESHII',
      'CILANTRO', 'ELMENUS', 'OTLOB', 'BREADFAST', 'RABBIT', 'UBER EATS',
    ];
    const groceries = [
      'SPINNEYS', 'CARREFOUR', 'HYPER', 'METRO', 'SEOUDI', 'KAZYON',
      'GOURMET', 'MARKET', 'GROCERY',
    ];
    const transport = [
      'UBER', 'CAREEM', 'SWVL', 'INDRIVE', 'DIDI', 'SHELL', 'TOTAL', 'MOBIL',
      'FUEL', 'TAXI', 'PARKING', 'EGYPTAIR',
    ];
    const shopping = [
      'AMAZON', 'NOON', 'PAYMOB', 'BAZAAR', 'JUMIA', 'SHEIN', 'MALL',
    ];
    const bills = ['FAWRY', 'VODAFONE', 'ETISALAT', 'ORANGE', 'WE', 'BILL'];
    const atm = ['ATM', 'WITHDRAWAL'];

    if (food.any((k) => upper.contains(k))) return SpendingCategory.food.label;
    if (groceries.any((k) => upper.contains(k))) {
      return SpendingCategory.groceries.label;
    }
    if (transport.any((k) => upper.contains(k))) {
      return SpendingCategory.transport.label;
    }
    if (shopping.any((k) => upper.contains(k))) {
      return SpendingCategory.shopping.label;
    }
    if (bills.any((k) => upper.contains(k))) return SpendingCategory.bills.label;
    if (atm.any((k) => upper.contains(k))) return SpendingCategory.atm.label;
    if (upper.contains('TRANSFER') || upper.contains('IPN') ||
        upper.contains('INSTAPAY')) {
      return SpendingCategory.transfers.label;
    }
    return SpendingCategory.other.label;
  }

  static int _levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;

    final m = a.length;
    final n = b.length;
    final dp = List.generate(m + 1, (_) => List.filled(n + 1, 0));

    for (var i = 0; i <= m; i++) {
      dp[i][0] = i;
    }
    for (var j = 0; j <= n; j++) {
      dp[0][j] = j;
    }

    for (var i = 1; i <= m; i++) {
      for (var j = 1; j <= n; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        dp[i][j] = min(
          min(dp[i - 1][j] + 1, dp[i][j - 1] + 1),
          dp[i - 1][j - 1] + cost,
        );
      }
    }
    return dp[m][n];
  }
}

String normalizeMerchant(String raw) => MerchantNormalizer.normalize(raw);

/// Stable key for learned merchant → category mappings.
String? merchantCategoryKey(String? merchantOrCounterparty) {
  if (merchantOrCounterparty == null || merchantOrCounterparty.trim().isEmpty) {
    return null;
  }
  return normalizeMerchant(merchantOrCounterparty.trim());
}

String spendingCategory(String? merchant, TransactionType type) =>
    MerchantNormalizer.spendingCategory(merchant, type);

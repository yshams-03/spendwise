/// Normalizes SMS sender addresses for dual-SIM and Egyptian bank shortcodes.
class SenderNormalizer {
  static const bankAliases = <String, String>{
    '19623': 'Bank2',
    '19700': 'CIB',
    'cib': 'CIB',
    'cibbank': 'CIB',
    'nbe': 'NBE',
    'qnb': 'QNB',
    'alexbank': 'AlexBank',
    'banquemisr': 'Banque Misr',
    'bm': 'Banque Misr',
    'fawry': 'Fawry',
    'vodafonecash': 'Vodafone Cash',
    'instapay': 'InstaPay',
  };

  /// Strip +20, 002, 02, spaces, dashes; keep digits and letters.
  static String normalize(String raw) {
    var s = raw.trim().toLowerCase();
    s = s.replaceAll(RegExp(r'[\s\-]'), '');

    // Remove country/operator prefixes repeatedly.
    for (final prefix in ['+20', '0020', '002', '20', '02']) {
      if (s.startsWith(prefix) && s.length > prefix.length + 3) {
        s = s.substring(prefix.length);
      }
    }

    // Arabic-Indic digits → ASCII.
    s = s.replaceAllMapped(RegExp(r'[٠-٩]'), (m) {
      return String.fromCharCode(m.group(0)!.codeUnitAt(0) - '٠'.codeUnitAt(0) + '0'.codeUnitAt(0));
    });

    return s;
  }

  /// Map normalized sender to bank display name, or null if unknown.
  static String? bankNameForSender(String? address) {
    if (address == null || address.isEmpty) return null;
    final n = normalize(address);

    // Shortcode match (digits only tail).
    final digits = n.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.endsWith('19623')) return 'Bank2';
    if (digits.endsWith('19700')) return 'CIB';

    for (final entry in bankAliases.entries) {
      if (n.contains(entry.key)) return entry.value;
    }

    // Name-based fallbacks.
    if (n.contains('cib')) return 'CIB';
    if (n.contains('nbe') || n.contains('nationalbank')) return 'NBE';
    if (n.contains('qnb')) return 'QNB';
    if (n.contains('alex')) return 'AlexBank';
    if (n.contains('misr') || n.contains('banque')) return 'Banque Misr';
    if (n.contains('fawry')) return 'Fawry';
    if (n.contains('vodafone')) return 'Vodafone Cash';
    if (n.contains('instapay') || n.contains('ipa')) return 'InstaPay';

    return null;
  }

  static bool matchesFilter(String? address, List<String> filters) {
    if (filters.isEmpty) return true;
    final n = normalize(address ?? '');
    for (final f in filters) {
      final nf = normalize(f);
      if (n.contains(nf) || nf.contains(n)) return true;
      final bank = bankNameForSender(address);
      if (bank != null && normalize(bank).contains(nf)) return true;
    }
    return false;
  }
}

/// Normalizes SMS sender addresses for matching configured bank senders.
class SenderAddressNormalizer {
  static String normalize(String sender) {
    var s = sender.trim();
    s = s.replaceAll(RegExp(r'^\+?20'), '');
    s = s.replaceAll(RegExp(r'^00'), '');
    s = s.replaceAll(RegExp(r'[\s\-]'), '');
    return s.toUpperCase();
  }

  static bool matches(String rawAddress, String configuredAddress) {
    final a = normalize(rawAddress);
    final b = normalize(configuredAddress);
    if (a == b) return true;
    // Shortcode tail match: +2019700 vs 19700
    if (a.endsWith(b) || b.endsWith(a)) {
      final shorter = a.length < b.length ? a : b;
      if (RegExp(r'^\d{4,6}$').hasMatch(shorter)) return true;
    }
    return false;
  }

  static bool matchesAny(String rawAddress, Iterable<String> configured) {
    for (final c in configured) {
      if (matches(rawAddress, c)) return true;
    }
    return false;
  }
}

/// Display label for a bank as shown in the device SMS app (message provider).
class SmsSenderDisplay {
  static String labelFromAddress(String? rawAddress) {
    if (rawAddress == null) return '';
    final trimmed = rawAddress.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.replaceAll(RegExp(r'\s+'), ' ');
  }
}

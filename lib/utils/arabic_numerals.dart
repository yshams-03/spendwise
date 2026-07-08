/// Converts Arabic-Indic digits (U+0660–U+0669) to Western digits.
String normalizeArabicNumerals(String input) {
  return input.replaceAllMapped(RegExp(r'[٠-٩]'), (match) {
    final code = match.group(0)!.codeUnitAt(0);
    return String.fromCharCode(code - 0x0660 + 0x30);
  });
}

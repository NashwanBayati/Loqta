/// Pure helpers for a reviewed marketplace listing. No database or device access.
String normalizeListingDigits(String raw) =>
    raw.replaceAllMapped(RegExp(r'[٠-٩۰-۹]'), (m) {
      final code = m[0]!.codeUnitAt(0);
      return (code >= 0x6f0 ? code - 0x6f0 : code - 0x660).toString();
    });

/// Commas/Arabic separators group thousands; dot/Arabic decimal separates cents.
/// Never silently parse 385,000 as 385 or an ambiguous decimal comma.
double? listingPrice(String raw, String currency, {bool allowZero = false}) {
  if (currency != 'IQD' && currency != 'USD') return null;
  final value = normalizeListingDigits(raw.trim())
      .replaceAll('٬', ',')
      .replaceAll('٫', '.');
  if (!RegExp(r'^(?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d{1,2})?$').hasMatch(value))
    return null;
  if (currency == 'IQD' && value.contains('.')) return null;
  final result = double.tryParse(value.replaceAll(',', ''));
  if (result == null ||
      !result.isFinite ||
      result > 1000000000000 ||
      (allowZero ? result < 0 : result <= 0))
    return null;
  return result;
}

String listingPriceLabel(double value, String currency) {
  final amount = value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(2);
  return '$amount $currency';
}

/// Only an explicit currency may be inferred from a historical service amount.
/// Bare historical numbers must be reviewed and assigned a currency by the owner.
({String amount, String? currency, bool negotiated}) parseServiceSalary(
  String raw,
) {
  final value = raw.trim();
  if (value.isEmpty ||
      value == 'حسب الاتفاق' ||
      value.toLowerCase() == 'by agreement') {
    return (amount: '', currency: null, negotiated: true);
  }
  final match = RegExp(
    r'^(.+?)\s*(IQD|USD)$',
    caseSensitive: false,
  ).firstMatch(value);
  if (match != null) {
    final code = match[2]!.toUpperCase();
    final amount = match[1]!.trim();
    if (listingPrice(amount, code) != null)
      return (amount: amount, currency: code, negotiated: false);
  }
  return (amount: value, currency: null, negotiated: false);
}

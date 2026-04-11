import 'package:intl/intl.dart';

/// Maps IETF language tags (and common locale strings) to ISO 4217 currency
/// codes. This is the same supported set as the Rust backend.
const _localeToCurrency = {
  'en_US': 'USD',
  'en_GB': 'GBP',
  'de_DE': 'EUR',
  'fr_FR': 'EUR',
  'es_ES': 'EUR',
  'it_IT': 'EUR',
  'nl_NL': 'EUR',
  'pt_PT': 'EUR',
  'ja_JP': 'JPY',
  'zh_CN': 'CNY',
  'zh_TW': 'TWD',
  'en_IN': 'INR',
  'hi_IN': 'INR',
  'en_AU': 'AUD',
  'en_CA': 'CAD',
  'fr_CA': 'CAD',
  'ko_KR': 'KRW',
  'pt_BR': 'BRL',
  'en_SG': 'SGD',
  'en_HK': 'HKD',
  'sv_SE': 'SEK',
  'nb_NO': 'NOK',
  'da_DK': 'DKK',
  'en_NZ': 'AUD',
};

/// Returns the ISO 4217 currency code inferred from the system locale.
/// Falls back to 'USD' when the locale is unknown.
String detectLocaleCurrency() {
  final locale = Intl.defaultLocale ?? 'en_US';

  // Exact match first (e.g., "en_US")
  if (_localeToCurrency.containsKey(locale)) {
    return _localeToCurrency[locale]!;
  }

  // Language-only match (e.g., "en" → "en_US")
  final lang = locale.split('_').first;
  final langMatch = _localeToCurrency.entries
      .where((e) => e.key.startsWith('${lang}_'))
      .map((e) => e.value)
      .firstOrNull;

  return langMatch ?? 'USD';
}

/// Formats [amountCents] as a human-readable currency string.
///
/// Example: `formatCurrency(1050, 'USD')` → `'$10.50'`
String formatCurrency(int amountCents, String currencyCode) {
  final amount = amountCents / 100.0;
  return NumberFormat.simpleCurrency(name: currencyCode).format(amount);
}

/// Formats just the numeric part without currency symbol for input display.
///
/// Example: `formatAmount(1050)` → `'10.50'`
String formatAmount(int amountCents) {
  return (amountCents / 100.0).toStringAsFixed(2);
}

/// Parses a decimal string entered by the user into an integer cents value.
/// Returns `null` if the string cannot be parsed or is non-positive.
///
/// Example: `parseToCents('10.50')` → `1050`
int? parseToCents(String input) {
  final trimmed = input.trim().replaceAll(',', '.');
  final value = double.tryParse(trimmed);
  if (value == null || value <= 0) return null;
  return (value * 100).round();
}

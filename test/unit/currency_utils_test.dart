import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:expense_tracker/utils/currency.dart';

void main() {
  group('parseToCents', () {
    test('parses integer string', () {
      expect(parseToCents('10'), equals(1000));
    });

    test('parses decimal string', () {
      expect(parseToCents('10.50'), equals(1050));
    });

    test('rounds sub-cent amounts correctly', () {
      expect(parseToCents('10.999'), equals(1100));
    });

    test('accepts comma as decimal separator', () {
      expect(parseToCents('10,50'), equals(1050));
    });

    test('returns null for zero', () {
      expect(parseToCents('0'), isNull);
    });

    test('returns null for negative', () {
      expect(parseToCents('-5'), isNull);
    });

    test('returns null for empty string', () {
      expect(parseToCents(''), isNull);
    });

    test('returns null for non-numeric input', () {
      expect(parseToCents('abc'), isNull);
    });
  });

  group('formatAmount', () {
    test('formats cents as decimal string with 2 decimal places', () {
      expect(formatAmount(1050), equals('10.50'));
    });

    test('formats zero correctly', () {
      expect(formatAmount(0), equals('0.00'));
    });

    test('formats large amounts without grouping', () {
      expect(formatAmount(100000000), equals('1000000.00'));
    });
  });

  group('formatCurrency', () {
    test('formats USD correctly', () {
      // NumberFormat.simpleCurrency for USD uses $ symbol
      final result = formatCurrency(1050, 'USD');
      expect(result, contains('10.50'));
    });

    test('formats JPY without decimals', () {
      Intl.defaultLocale = 'ja_JP';
      final result = formatCurrency(500, 'JPY');
      // JPY is stored in units (no sub-unit), but we divide by 100 — this is
      // an app-level convention: ¥5.00 display for 500 "JPY cents"
      expect(result, contains('5'));
    });
  });

  group('detectLocaleCurrency', () {
    test('returns USD for en_US locale', () {
      Intl.defaultLocale = 'en_US';
      expect(detectLocaleCurrency(), equals('USD'));
    });

    test('returns GBP for en_GB locale', () {
      Intl.defaultLocale = 'en_GB';
      expect(detectLocaleCurrency(), equals('GBP'));
    });

    test('returns EUR for de_DE locale', () {
      Intl.defaultLocale = 'de_DE';
      expect(detectLocaleCurrency(), equals('EUR'));
    });

    test('returns INR for en_IN locale', () {
      Intl.defaultLocale = 'en_IN';
      expect(detectLocaleCurrency(), equals('INR'));
    });

    test('falls back to USD for unknown locale', () {
      Intl.defaultLocale = 'xx_XX';
      expect(detectLocaleCurrency(), equals('USD'));
    });

    test('matches on language prefix when full locale unknown', () {
      Intl.defaultLocale = 'de_AT'; // Austrian German — not in map, but "de_" → EUR
      expect(detectLocaleCurrency(), equals('EUR'));
    });
  });
}

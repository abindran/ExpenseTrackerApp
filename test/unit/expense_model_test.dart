import 'package:flutter_test/flutter_test.dart';

import 'package:expense_tracker/models/expense.dart';

void main() {
  group('Expense.amountDecimal', () {
    test('converts cents to decimal correctly', () {
      final e = Expense()..amountCents = 1050;
      expect(e.amountDecimal, equals(10.50));
    });

    test('zero cents returns 0.0', () {
      final e = Expense()..amountCents = 0;
      expect(e.amountDecimal, equals(0.0));
    });

    test('1 cent returns 0.01', () {
      final e = Expense()..amountCents = 1;
      expect(e.amountDecimal, closeTo(0.01, 0.0001));
    });

    test('large amounts do not lose precision', () {
      final e = Expense()..amountCents = 100000000; // $1,000,000
      expect(e.amountDecimal, equals(1000000.0));
    });
  });

  group('Expense.isToday', () {
    test('expense dated today is recognised as today', () {
      final e = Expense()..date = DateTime.now();
      expect(e.isToday, isTrue);
    });

    test('expense dated yesterday is not today', () {
      final e = Expense()
        ..date = DateTime.now().subtract(const Duration(days: 1));
      expect(e.isToday, isFalse);
    });

    test('expense dated tomorrow is not today', () {
      final e = Expense()
        ..date = DateTime.now().add(const Duration(days: 1));
      expect(e.isToday, isFalse);
    });
  });
}

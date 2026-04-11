import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:expense_tracker/models/expense.dart';
import 'package:expense_tracker/providers/providers.dart';
import 'package:expense_tracker/screens/home_screen.dart';

// ── Stub providers ─────────────────────────────────────────────────────────
//
// We override the real async providers with synchronous stubs so widget tests
// run instantly without a real Isar instance (which needs platform channels).

class _ExpenseData {
  const _ExpenseData({required this.cents, required this.desc, required this.date});
  final int cents;
  final String desc;
  final DateTime date;
}

Expense _makeExpense(_ExpenseData d) {
  return Expense()
    ..serverId = 'srv_${d.desc}'
    ..userId = 'local'
    ..amountCents = d.cents
    ..currency = 'USD'
    ..date = d.date
    ..description = d.desc
    ..softDeleted = false
    ..updatedAt = DateTime.now();
}

Widget _buildTestApp(List<Override> overrides) {
  return ProviderScope(
    overrides: overrides,
    child: const MaterialApp(home: HomeScreen()),
  );
}

void main() {
  group('HomeScreen', () {
    testWidgets('shows empty state when no expenses', (tester) async {
      await tester.pumpWidget(_buildTestApp([
        expensesProvider.overrideWith(() => _StubExpensesNotifier([])),
        dbInitProvider.overrideWith((ref) async {}),
        currencyProvider.overrideWith((ref) => 'USD'),
      ]));
      await tester.pump();

      expect(find.text('No expenses yet'), findsOneWidget);
      expect(find.text('Tap + to log your first one'), findsOneWidget);
    });

    testWidgets('shows today total in header', (tester) async {
      final today = DateTime.now();
      final expenses = [
        _makeExpense(_ExpenseData(cents: 1050, desc: 'Coffee', date: today)),
        _makeExpense(_ExpenseData(cents: 2500, desc: 'Lunch', date: today)),
      ];

      await tester.pumpWidget(_buildTestApp([
        expensesProvider.overrideWith(() => _StubExpensesNotifier(expenses)),
        dbInitProvider.overrideWith((ref) async {}),
        currencyProvider.overrideWith((ref) => 'USD'),
      ]));
      await tester.pump();

      // Total = 1050 + 2500 = 3550 cents = $35.50
      expect(find.textContaining('35.50'), findsWidgets);
    });

    testWidgets('shows expense descriptions in the list', (tester) async {
      final today = DateTime.now();
      final expenses = [
        _makeExpense(_ExpenseData(cents: 500, desc: 'Coffee', date: today)),
        _makeExpense(_ExpenseData(cents: 1200, desc: 'Bus fare', date: today)),
      ];

      await tester.pumpWidget(_buildTestApp([
        expensesProvider.overrideWith(() => _StubExpensesNotifier(expenses)),
        dbInitProvider.overrideWith((ref) async {}),
        currencyProvider.overrideWith((ref) => 'USD'),
      ]));
      await tester.pump();

      expect(find.text('Coffee'), findsOneWidget);
      expect(find.text('Bus fare'), findsOneWidget);
    });

    testWidgets('FAB is present and labelled', (tester) async {
      await tester.pumpWidget(_buildTestApp([
        expensesProvider.overrideWith(() => _StubExpensesNotifier([])),
        dbInitProvider.overrideWith((ref) async {}),
        currencyProvider.overrideWith((ref) => 'USD'),
      ]));
      await tester.pump();

      expect(find.text('Add Expense'), findsOneWidget);
    });

    testWidgets('shows "spent today" subtitle', (tester) async {
      await tester.pumpWidget(_buildTestApp([
        expensesProvider.overrideWith(() => _StubExpensesNotifier([])),
        dbInitProvider.overrideWith((ref) async {}),
        currencyProvider.overrideWith((ref) => 'USD'),
      ]));
      await tester.pump();

      expect(find.text('spent today'), findsOneWidget);
    });
  });
}

// ── Stub notifier ──────────────────────────────────────────────────────────

class _StubExpensesNotifier extends ExpensesNotifier {
  _StubExpensesNotifier(this._expenses);

  final List<Expense> _expenses;

  @override
  Future<List<Expense>> build() async => _expenses;
}

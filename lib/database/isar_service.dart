import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';

import '../models/category.dart';
import '../models/expense.dart';
import '../models/tag.dart';

/// Singleton service that owns the Isar instance and exposes typed CRUD
/// operations for Expense, Category, and Tag collections.
class IsarService {
  IsarService._();
  static final IsarService instance = IsarService._();

  late final Isar _isar;
  bool _initialised = false;

  /// Opens the Isar database. Safe to call multiple times (no-op after first).
  Future<void> init() async {
    if (_initialised) return;
    final dir = await getApplicationDocumentsDirectory();
    _isar = await Isar.open(
      [ExpenseSchema, CategorySchema, TagSchema],
      directory: dir.path,
      name: 'expense_tracker',
    );
    await _seedDefaultCategories();
    _initialised = true;
  }

  // ── Categories ─────────────────────────────────────────────────────────────

  Future<List<Category>> getCategories() {
    return _isar.categorys
        .filter()
        .softDeletedEqualTo(false)
        .sortByName()
        .findAll();
  }

  Future<Id> saveCategory(Category category) {
    return _isar.writeTxn(() => _isar.categorys.put(category));
  }

  Future<void> softDeleteCategory(Id id) async {
    await _isar.writeTxn(() async {
      final cat = await _isar.categorys.get(id);
      if (cat == null) return;
      cat
        ..softDeleted = true
        ..updatedAt = DateTime.now();
      await _isar.categorys.put(cat);
    });
  }

  /// Seeds built-in categories on first launch (skipped if already present).
  Future<void> _seedDefaultCategories() async {
    final count = await _isar.categorys.count();
    if (count > 0) return;

    final defaults = kDefaultCategories.map((pair) {
      return Category()
        ..serverId = 'local_${pair.$1.toLowerCase().replaceAll(' ', '_')}'
        ..userId = 'local'
        ..name = pair.$1
        ..emoji = pair.$2
        ..softDeleted = false
        ..updatedAt = DateTime.now();
    }).toList();

    await _isar.writeTxn(() => _isar.categorys.putAll(defaults));
  }

  // ── Expenses ───────────────────────────────────────────────────────────────

  /// Returns all active (non-deleted) expenses, newest first.
  Future<List<Expense>> getExpenses() {
    return _isar.expenses
        .filter()
        .softDeletedEqualTo(false)
        .sortByDateDesc()
        .findAll();
  }

  /// Returns active expenses whose date falls on [date] (local time).
  Future<List<Expense>> getExpensesForDay(DateTime date) {
    final start = DateTime(date.year, date.month, date.day);
    final end = DateTime(date.year, date.month, date.day, 23, 59, 59, 999);
    return _isar.expenses
        .filter()
        .softDeletedEqualTo(false)
        .dateBetween(start, end)
        .sortByDateDesc()
        .findAll();
  }

  /// Sums amountCents for [date] — used by the Daily Spending Glance header.
  Future<int> getDailyTotal(DateTime date) async {
    final expenses = await getExpensesForDay(date);
    return expenses.fold<int>(0, (sum, e) => sum + e.amountCents);
  }

  Future<Id> saveExpense(Expense expense) {
    return _isar.writeTxn(() => _isar.expenses.put(expense));
  }

  Future<void> softDeleteExpense(Id id) async {
    await _isar.writeTxn(() async {
      final expense = await _isar.expenses.get(id);
      if (expense == null) return;
      expense
        ..softDeleted = true
        ..updatedAt = DateTime.now();
      await _isar.expenses.put(expense);
    });
  }

  // ── Tags ───────────────────────────────────────────────────────────────────

  Future<List<Tag>> getTags() {
    return _isar.tags
        .filter()
        .softDeletedEqualTo(false)
        .sortByName()
        .findAll();
  }

  Future<Id> saveTag(Tag tag) {
    return _isar.writeTxn(() => _isar.tags.put(tag));
  }

  Future<void> softDeleteTag(Id id) async {
    await _isar.writeTxn(() async {
      final tag = await _isar.tags.get(id);
      if (tag == null) return;
      tag
        ..softDeleted = true
        ..updatedAt = DateTime.now();
      await _isar.tags.put(tag);
    });
  }

  // ── Reporting helpers ──────────────────────────────────────────────────────

  /// Returns all active expenses for a given [year] and [month] (1-based).
  Future<List<Expense>> getExpensesForMonth(int year, int month) {
    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 1).subtract(const Duration(milliseconds: 1));
    return _isar.expenses
        .filter()
        .softDeletedEqualTo(false)
        .dateBetween(start, end)
        .sortByDate()
        .findAll();
  }

  /// Returns a map of {day → totalCents} for a given month.
  Future<Map<int, int>> getDailyTotalsForMonth(int year, int month) async {
    final expenses = await getExpensesForMonth(year, month);
    final totals = <int, int>{};
    for (final e in expenses) {
      final day = e.date.day;
      totals[day] = (totals[day] ?? 0) + e.amountCents;
    }
    return totals;
  }

  /// Returns a map of {categoryServerId → totalCents} for a given month.
  Future<Map<String, int>> getCategoryTotalsForMonth(int year, int month) async {
    final expenses = await getExpensesForMonth(year, month);
    final totals = <String, int>{};
    for (final e in expenses) {
      final key = e.categoryServerId ?? '__uncategorised__';
      totals[key] = (totals[key] ?? 0) + e.amountCents;
    }
    return totals;
  }

  // ── Sync helpers ───────────────────────────────────────────────────────────

  /// Returns all records modified after [since] for upload to the backend.
  Future<List<Expense>> getExpensesModifiedSince(DateTime since) {
    return _isar.expenses
        .filter()
        .updatedAtGreaterThan(since)
        .findAll();
  }

  Future<List<Category>> getCategoriesModifiedSince(DateTime since) {
    return _isar.categorys
        .filter()
        .updatedAtGreaterThan(since)
        .findAll();
  }
}

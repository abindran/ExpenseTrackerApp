import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/isar_service.dart';
import '../models/category.dart';
import '../models/expense.dart';
import '../models/tag.dart';
import '../services/clerk_service.dart';
import '../services/sync_service.dart';
export '../services/clerk_service.dart' show ClerkResult, ClerkSuccess, ClerkNeedsVerification, ClerkError;
import '../utils/currency.dart';

// ── Clerk Auth ─────────────────────────────────────────────────────────────

enum AuthState { loading, signedOut, signedIn }

class ClerkAuthNotifier extends AsyncNotifier<AuthState> {
  @override
  Future<AuthState> build() async {
    final loggedIn = await ClerkService.instance.isLoggedIn;
    return loggedIn ? AuthState.signedIn : AuthState.signedOut;
  }

  /// Returns the raw [ClerkResult] so the UI can handle verification steps.
  Future<ClerkResult> signIn(String email, String password) async {
    state = const AsyncValue.loading();
    final result = await ClerkService.instance.signIn(email, password);
    if (result is ClerkSuccess) {
      state = const AsyncValue.data(AuthState.signedIn);
      SyncService.instance.sync().ignore();
    } else {
      state = const AsyncValue.data(AuthState.signedOut);
    }
    return result;
  }

  Future<ClerkResult> signUp(String email, String password) async {
    state = const AsyncValue.loading();
    final result = await ClerkService.instance.signUp(email, password);
    if (result is ClerkSuccess) {
      state = const AsyncValue.data(AuthState.signedIn);
      SyncService.instance.sync().ignore();
    } else {
      state = const AsyncValue.data(AuthState.signedOut);
    }
    return result;
  }

  Future<ClerkResult> verifyEmail(String signUpId, String code) async {
    final result = await ClerkService.instance.verifyEmail(signUpId, code);
    if (result is ClerkSuccess) {
      state = const AsyncValue.data(AuthState.signedIn);
      SyncService.instance.sync().ignore();
    }
    return result;
  }

  Future<void> signOut() async {
    await ClerkService.instance.signOut();
    state = const AsyncValue.data(AuthState.signedOut);
  }
}

final clerkAuthProvider =
    AsyncNotifierProvider<ClerkAuthNotifier, AuthState>(ClerkAuthNotifier.new);

// ── Database initialisation ────────────────────────────────────────────────

/// Resolves once the Isar database is open and default categories are seeded.
final dbInitProvider = FutureProvider<void>((ref) async {
  await IsarService.instance.init();
});

// ── Currency ───────────────────────────────────────────────────────────────

/// The user's active currency code (detected from system locale, overridable).
final currencyProvider = StateProvider<String>((ref) => detectLocaleCurrency());

// ── Categories ─────────────────────────────────────────────────────────────

class CategoriesNotifier extends AsyncNotifier<List<Category>> {
  @override
  Future<List<Category>> build() async {
    await ref.watch(dbInitProvider.future);
    return IsarService.instance.getCategories();
  }

  Future<void> add({required String name, required String emoji}) async {
    final category = Category()
      ..serverId = 'local_${DateTime.now().millisecondsSinceEpoch}'
      ..userId = 'local'
      ..name = name
      ..emoji = emoji
      ..softDeleted = false
      ..updatedAt = DateTime.now();
    await IsarService.instance.saveCategory(category);
    ref.invalidateSelf();
  }

  Future<void> delete(int id) async {
    await IsarService.instance.softDeleteCategory(id);
    ref.invalidateSelf();
  }
}

final categoriesProvider =
    AsyncNotifierProvider<CategoriesNotifier, List<Category>>(
  CategoriesNotifier.new,
);

// ── Expenses ───────────────────────────────────────────────────────────────

class ExpensesNotifier extends AsyncNotifier<List<Expense>> {
  @override
  Future<List<Expense>> build() async {
    await ref.watch(dbInitProvider.future);
    return IsarService.instance.getExpenses();
  }

  Future<void> add({
    required int amountCents,
    required String currency,
    required DateTime date,
    String? categoryServerId,
    String description = '',
    List<String> tagServerIds = const [],
  }) async {
    final expense = Expense()
      ..serverId = 'local_${DateTime.now().millisecondsSinceEpoch}'
      ..userId = 'local'
      ..amountCents = amountCents
      ..currency = currency
      ..date = date
      ..categoryServerId = categoryServerId
      ..description = description
      ..tagServerIds = tagServerIds
      ..softDeleted = false
      ..updatedAt = DateTime.now();
    await IsarService.instance.saveExpense(expense);
    ref.invalidateSelf();
  }

  Future<void> delete(int id) async {
    await IsarService.instance.softDeleteExpense(id);
    ref.invalidateSelf();
  }
}

final expensesProvider =
    AsyncNotifierProvider<ExpensesNotifier, List<Expense>>(
  ExpensesNotifier.new,
);

// ── Daily total ────────────────────────────────────────────────────────────

/// Today's total spending in cents, derived from [expensesProvider].
final todayTotalProvider = Provider<int>((ref) {
  final expensesAsync = ref.watch(expensesProvider);
  return expensesAsync.when(
    data: (expenses) {
      final today = DateTime.now();
      return expenses
          .where((e) =>
              !e.softDeleted &&
              e.date.year == today.year &&
              e.date.month == today.month &&
              e.date.day == today.day)
          .fold(0, (sum, e) => sum + e.amountCents);
    },
    loading: () => 0,
    error: (_, __) => 0,
  );
});

// ── Tags ───────────────────────────────────────────────────────────────────

class TagsNotifier extends AsyncNotifier<List<Tag>> {
  @override
  Future<List<Tag>> build() async {
    await ref.watch(dbInitProvider.future);
    return IsarService.instance.getTags();
  }

  Future<void> add(String name) async {
    final tag = Tag()
      ..serverId = 'local_${DateTime.now().millisecondsSinceEpoch}'
      ..userId = 'local'
      ..name = name
      ..softDeleted = false
      ..updatedAt = DateTime.now();
    await IsarService.instance.saveTag(tag);
    ref.invalidateSelf();
  }

  Future<void> delete(int id) async {
    await IsarService.instance.softDeleteTag(id);
    ref.invalidateSelf();
  }
}

final tagsProvider = AsyncNotifierProvider<TagsNotifier, List<Tag>>(
  TagsNotifier.new,
);

// ── Reporting ──────────────────────────────────────────────────────────────

/// The month currently shown in the Reports screen (defaults to this month).
final reportingMonthProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month);
});

/// Daily totals {day → cents} for the selected reporting month.
final dailyTotalsProvider = FutureProvider<Map<int, int>>((ref) async {
  await ref.watch(dbInitProvider.future);
  final month = ref.watch(reportingMonthProvider);
  return IsarService.instance.getDailyTotalsForMonth(month.year, month.month);
});

/// Category totals {categoryServerId → cents} for the selected reporting month.
final categoryTotalsProvider = FutureProvider<Map<String, int>>((ref) async {
  await ref.watch(dbInitProvider.future);
  final month = ref.watch(reportingMonthProvider);
  return IsarService.instance.getCategoryTotalsForMonth(month.year, month.month);
});

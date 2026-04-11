import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../providers/providers.dart';
import '../utils/currency.dart';
import '../widgets/expense_list_tile.dart';
import 'add_expense_screen.dart';
import 'reports_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: IndexedStack(
        index: _tab,
        children: const [_ExpensesTab(), ReportsScreen()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Expenses'),
          NavigationDestination(icon: Icon(Icons.bar_chart_outlined), label: 'Reports'),
        ],
      ),
      floatingActionButton: _tab == 0
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AddExpenseScreen()),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Add Expense'),
            )
          : null,
    );
  }
}

/// The expenses tab — Daily Spending Glance + search bar + list.
class _ExpensesTab extends ConsumerStatefulWidget {
  const _ExpensesTab();

  @override
  ConsumerState<_ExpensesTab> createState() => _ExpensesTabState();
}

class _ExpensesTabState extends ConsumerState<_ExpensesTab> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _filterCategoryId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final expensesAsync = ref.watch(expensesProvider);
    final todayTotal = ref.watch(todayTotalProvider);
    final currency = ref.watch(currencyProvider);
    final categoriesAsync = ref.watch(categoriesProvider);

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DailyGlanceHeader(totalCents: todayTotal, currency: currency),
          // ── Search bar ────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search expenses…',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.grey[100],
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          // ── Category filter chips ─────────────────────────────────────
          categoriesAsync.whenOrNull(
            data: (cats) => cats.isEmpty
                ? null
                : _CategoryFilterRow(
                    categories: cats,
                    selectedId: _filterCategoryId,
                    onSelected: (id) =>
                        setState(() => _filterCategoryId = id),
                  ),
          ) ?? const SizedBox.shrink(),
          const Divider(height: 1),
          // ── Expense list ──────────────────────────────────────────────
          Expanded(
            child: expensesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error loading expenses:\n$e')),
              data: (expenses) {
                var active = expenses.where((e) => !e.softDeleted).toList();

                // Apply search query
                if (_query.isNotEmpty) {
                  active = active
                      .where((e) =>
                          e.description.toLowerCase().contains(_query))
                      .toList();
                }

                // Apply category filter
                if (_filterCategoryId != null) {
                  active = active
                      .where((e) => e.categoryServerId == _filterCategoryId)
                      .toList();
                }

                if (active.isEmpty) {
                  return _query.isNotEmpty || _filterCategoryId != null
                      ? const _NoResultsState()
                      : const _EmptyState();
                }
                return _ExpenseGroupedList(expenses: active);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryFilterRow extends StatelessWidget {
  const _CategoryFilterRow({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
  });

  final List categories;
  final String? selectedId;
  final void Function(String?) onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        children: [
          _FilterChip(
            label: 'All',
            selected: selectedId == null,
            onTap: () => onSelected(null),
          ),
          ...categories.map((cat) => _FilterChip(
                label: '${cat.emoji} ${cat.name}',
                selected: cat.serverId == selectedId,
                onTap: () => onSelected(
                    cat.serverId == selectedId ? null : cat.serverId),
              )),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: selected
              ? Theme.of(context).colorScheme.primary
              : Colors.grey[100],
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: selected ? Colors.white : Colors.grey[700],
          ),
        ),
      ),
    );
  }
}

class _NoResultsState extends StatelessWidget {
  const _NoResultsState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('🔍', style: const TextStyle(fontSize: 40)),
          const SizedBox(height: 12),
          Text('No matching expenses',
              style: Theme.of(context).textTheme.titleSmall),
        ],
      ),
    );
  }
}

// ── Daily Glance Header ────────────────────────────────────────────────────

class _DailyGlanceHeader extends StatelessWidget {
  const _DailyGlanceHeader({required this.totalCents, required this.currency});

  final int totalCents;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = DateTime.now();

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            DateFormat('EEEE, MMMM d').format(today),
            style: theme.textTheme.bodyMedium?.copyWith(color: Colors.grey[500]),
          ),
          const SizedBox(height: 6),
          Text(
            formatCurrency(totalCents, currency),
            style: theme.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.bold,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            "spent today",
            style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey[400]),
          ),
        ],
      ),
    );
  }
}

// ── Expense list grouped by date ───────────────────────────────────────────

class _ExpenseGroupedList extends StatelessWidget {
  const _ExpenseGroupedList({required this.expenses});

  final List expenses;

  @override
  Widget build(BuildContext context) {
    // Group expenses by date (day only)
    final grouped = <String, List>{}; // key: "YYYY-MM-DD"
    for (final e in expenses) {
      final key = DateFormat('yyyy-MM-dd').format(e.date);
      grouped.putIfAbsent(key, () => []).add(e);
    }

    final sortedKeys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    return ListView.builder(
      itemCount: sortedKeys.length,
      itemBuilder: (ctx, i) {
        final key = sortedKeys[i];
        final dayExpenses = grouped[key]!;
        final date = DateTime.parse(key);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DateSectionHeader(date: date, expenses: dayExpenses),
            ...dayExpenses.map((e) => ExpenseListTile(expense: e)),
          ],
        );
      },
    );
  }
}

class _DateSectionHeader extends StatelessWidget {
  const _DateSectionHeader({required this.date, required this.expenses});

  final DateTime date;
  final List expenses;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isToday = date.year == now.year && date.month == now.month && date.day == now.day;
    final isYesterday = date.year == now.year &&
        date.month == now.month &&
        date.day == now.day - 1;

    String label;
    if (isToday) {
      label = 'Today';
    } else if (isYesterday) {
      label = 'Yesterday';
    } else {
      label = DateFormat('EEEE, MMM d').format(date);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Colors.grey[500],
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

// ── Empty state ────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('💸', style: const TextStyle(fontSize: 52)),
          const SizedBox(height: 16),
          Text(
            'No expenses yet',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            'Tap + to log your first one',
            style: TextStyle(color: Colors.grey[400]),
          ),
        ],
      ),
    );
  }
}

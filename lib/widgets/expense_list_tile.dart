import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../models/category.dart';
import '../models/expense.dart';
import '../providers/providers.dart';
import '../utils/currency.dart';

class ExpenseListTile extends ConsumerWidget {
  const ExpenseListTile({
    super.key,
    required this.expense,
    this.onDelete,
  });

  final Expense expense;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final category = categoriesAsync.whenOrNull(
      data: (cats) => cats.where((c) => c.serverId == expense.categoryServerId).firstOrNull,
    );

    return Dismissible(
      key: ValueKey(expense.id),
      direction: DismissDirection.endToStart,
      background: _deleteBackground(),
      onDismissed: (_) {
        ref.read(expensesProvider.notifier).delete(expense.id);
        onDelete?.call();
      },
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        leading: _CategoryEmoji(category: category),
        title: Text(
          expense.description.isNotEmpty ? expense.description : (category?.name ?? 'Expense'),
          style: const TextStyle(fontWeight: FontWeight.w500),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          DateFormat('MMM d, h:mm a').format(expense.date),
          style: TextStyle(color: Colors.grey[500], fontSize: 12),
        ),
        trailing: Text(
          formatCurrency(expense.amountCents, expense.currency),
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
      ),
    );
  }

  Widget _deleteBackground() {
    return Container(
      color: Colors.red[400],
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 20),
      child: const Icon(Icons.delete_outline, color: Colors.white),
    );
  }
}

class _CategoryEmoji extends StatelessWidget {
  const _CategoryEmoji({this.category});

  final Category? category;

  @override
  Widget build(BuildContext context) {
    final emoji = category?.emoji ?? '📦';
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Text(emoji, style: const TextStyle(fontSize: 22)),
    );
  }
}

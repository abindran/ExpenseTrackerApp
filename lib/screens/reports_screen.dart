import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../providers/providers.dart';
import '../utils/currency.dart';

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(reportingMonthProvider);
    final currency = ref.watch(currencyProvider);
    final dailyAsync = ref.watch(dailyTotalsProvider);
    final categoryAsync = ref.watch(categoryTotalsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Text('Reports', style: TextStyle(fontWeight: FontWeight.w600)),
        actions: [
          _MonthStepper(month: month, onChanged: (m) {
            ref.read(reportingMonthProvider.notifier).state = m;
          }),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // ── Monthly total ───────────────────────────────────────────────
          _MonthlyTotalCard(
            month: month,
            dailyAsync: dailyAsync,
            currency: currency,
          ),

          const SizedBox(height: 24),

          // ── Daily bar chart ─────────────────────────────────────────────
          Text('Daily Spending',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          _DailyBarChart(month: month, dailyAsync: dailyAsync, currency: currency),

          const SizedBox(height: 28),

          // ── Category breakdown ──────────────────────────────────────────
          Text('By Category',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          _CategoryBreakdown(
            categoryAsync: categoryAsync,
            categoriesAsync: categoriesAsync,
            currency: currency,
          ),
        ],
      ),
    );
  }
}

// ── Month stepper ──────────────────────────────────────────────────────────

class _MonthStepper extends StatelessWidget {
  const _MonthStepper({required this.month, required this.onChanged});

  final DateTime month;
  final void Function(DateTime) onChanged;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isCurrentMonth = month.year == now.year && month.month == now.month;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: () => onChanged(DateTime(month.year, month.month - 1)),
        ),
        Text(DateFormat('MMM yyyy').format(month),
            style: const TextStyle(fontWeight: FontWeight.w600)),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          onPressed: isCurrentMonth
              ? null
              : () => onChanged(DateTime(month.year, month.month + 1)),
        ),
      ],
    );
  }
}

// ── Monthly total card ─────────────────────────────────────────────────────

class _MonthlyTotalCard extends StatelessWidget {
  const _MonthlyTotalCard({
    required this.month,
    required this.dailyAsync,
    required this.currency,
  });

  final DateTime month;
  final AsyncValue<Map<int, int>> dailyAsync;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final totalCents = dailyAsync.whenOrNull(
          data: (map) => map.values.fold<int>(0, (s, v) => s + v),
        ) ??
        0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer.withAlpha(80),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            DateFormat('MMMM yyyy').format(month),
            style: TextStyle(color: Colors.grey[600], fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            formatCurrency(totalCents, currency),
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  letterSpacing: -1,
                ),
          ),
          const SizedBox(height: 2),
          Text('total spent', style: TextStyle(color: Colors.grey[400], fontSize: 12)),
        ],
      ),
    );
  }
}

// ── Daily bar chart ────────────────────────────────────────────────────────

class _DailyBarChart extends StatelessWidget {
  const _DailyBarChart({
    required this.month,
    required this.dailyAsync,
    required this.currency,
  });

  final DateTime month;
  final AsyncValue<Map<int, int>> dailyAsync;
  final String currency;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 180,
      child: dailyAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (dailyTotals) {
          if (dailyTotals.isEmpty) {
            return Center(
              child: Text('No data for this month',
                  style: TextStyle(color: Colors.grey[400])),
            );
          }

          final daysInMonth =
              DateTime(month.year, month.month + 1, 0).day;
          final maxCents =
              dailyTotals.values.fold<int>(0, (m, v) => v > m ? v : m);

          final bars = List.generate(daysInMonth, (i) {
            final day = i + 1;
            final cents = dailyTotals[day] ?? 0;
            return BarChartGroupData(
              x: day,
              barRods: [
                BarChartRodData(
                  toY: cents / 100.0,
                  color: Theme.of(context).colorScheme.primary,
                  width: daysInMonth > 20 ? 6 : 10,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                ),
              ],
            );
          });

          return BarChart(
            BarChartData(
              barGroups: bars,
              maxY: (maxCents / 100.0) * 1.2,
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      final day = value.toInt();
                      if (day % 5 != 0 && day != 1) {
                        return const SizedBox.shrink();
                      }
                      return Text(
                        '$day',
                        style: TextStyle(fontSize: 10, color: Colors.grey[400]),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    return BarTooltipItem(
                      formatCurrency((rod.toY * 100).round(), currency),
                      const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ── Category breakdown (horizontal progress bars) ─────────────────────────

class _CategoryBreakdown extends StatelessWidget {
  const _CategoryBreakdown({
    required this.categoryAsync,
    required this.categoriesAsync,
    required this.currency,
  });

  final AsyncValue<Map<String, int>> categoryAsync;
  final AsyncValue<List> categoriesAsync;
  final String currency;

  @override
  Widget build(BuildContext context) {
    return categoryAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (catTotals) {
        if (catTotals.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text('No expenses this month',
                  style: TextStyle(color: Colors.grey[400])),
            ),
          );
        }

        final categories = categoriesAsync.whenOrNull(data: (c) => c) ?? [];
        final total = catTotals.values.fold<int>(0, (s, v) => s + v);

        // Sort by descending spend.
        final sorted = catTotals.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

        return Column(
          children: sorted.map((entry) {
            final catId = entry.key;
            final cents = entry.value;
            final fraction = total == 0 ? 0.0 : cents / total;

            final cat = categories.where((c) => c.serverId == catId).firstOrNull;
            final emoji = cat?.emoji ?? '📦';
            final name = catId == '__uncategorised__'
                ? 'Uncategorised'
                : (cat?.name ?? catId);

            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _CategoryBar(
                emoji: emoji,
                name: name,
                fraction: fraction,
                amount: formatCurrency(cents, currency),
                color: Theme.of(context).colorScheme.primary,
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.emoji,
    required this.name,
    required this.fraction,
    required this.amount,
    required this.color,
  });

  final String emoji;
  final String name;
  final double fraction;
  final String amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 16)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(name,
                  style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
            ),
            Text(amount,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 6,
            backgroundColor: Colors.grey[100],
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '${(fraction * 100).toStringAsFixed(0)}%',
          style: TextStyle(fontSize: 11, color: Colors.grey[400]),
        ),
      ],
    );
  }
}

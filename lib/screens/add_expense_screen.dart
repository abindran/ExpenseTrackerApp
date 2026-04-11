import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../models/category.dart';
import '../providers/providers.dart';
import '../utils/currency.dart';
import '../utils/voice_parser.dart';
import '../widgets/category_selector.dart';
import '../widgets/voice_input_button.dart';

class AddExpenseScreen extends ConsumerStatefulWidget {
  const AddExpenseScreen({super.key});

  @override
  ConsumerState<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends ConsumerState<AddExpenseScreen> {
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  DateTime _selectedDate = DateTime.now();
  Category? _selectedCategory;
  bool _saving = false;

  /// Called by [VoiceInputButton] after the user speaks.
  void _onVoiceResult(VoiceParseResult result) {
    if (result.amountCents != null) {
      _amountController.text = formatAmount(result.amountCents!);
    }
    if (result.descriptionHint != null && _descriptionController.text.isEmpty) {
      _descriptionController.text = result.descriptionHint!;
    }
    // If a specific currency was mentioned, update the app currency provider.
    if (result.currency != null) {
      ref.read(currencyProvider.notifier).state = result.currency!;
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final amountCents = parseToCents(_amountController.text);
    if (amountCents == null) return;

    setState(() => _saving = true);

    try {
      await ref.read(expensesProvider.notifier).add(
            amountCents: amountCents,
            currency: ref.read(currencyProvider),
            date: _selectedDate,
            categoryServerId: _selectedCategory?.serverId,
            description: _descriptionController.text.trim(),
          );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _selectedDate = DateTime(
            picked.year,
            picked.month,
            picked.day,
            _selectedDate.hour,
            _selectedDate.minute,
          ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(currencyProvider);
    final now = DateTime.now();
    final isToday = _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('New Expense', style: TextStyle(fontWeight: FontWeight.w600)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: VoiceInputButton(onResult: _onVoiceResult),
          ),
          TextButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            // ── Amount ────────────────────────────────────────────────────
            _AmountField(
              controller: _amountController,
              currency: currency,
            ),

            const SizedBox(height: 8),

            // ── Category ──────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Text(
                'Category',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[500],
                ),
              ),
            ),
            CategorySelector(
              selectedServerId: _selectedCategory?.serverId,
              onSelected: (cat) => setState(() => _selectedCategory = cat),
            ),

            const _Divider(),

            // ── Description ───────────────────────────────────────────────
            _LabelledField(
              label: 'Note',
              child: TextFormField(
                controller: _descriptionController,
                maxLength: 500,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'What was this for?',
                  border: InputBorder.none,
                  counterText: '',
                ),
              ),
            ),

            const _Divider(),

            // ── Date ──────────────────────────────────────────────────────
            _LabelledField(
              label: 'Date',
              trailing: GestureDetector(
                onTap: _pickDate,
                child: Text(
                  isToday ? 'Today' : DateFormat('MMM d, yyyy').format(_selectedDate),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),

            const _Divider(),
          ],
        ),
      ),
    );
  }
}

// ── Amount input ───────────────────────────────────────────────────────────

class _AmountField extends StatelessWidget {
  const _AmountField({required this.controller, required this.currency});

  final TextEditingController controller;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final symbol = NumberFormat.simpleCurrency(name: currency).currencySymbol;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            symbol,
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w300,
                  color: Colors.grey[400],
                ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextFormField(
              controller: controller,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
              ],
              style: Theme.of(context)
                  .textTheme
                  .displaySmall
                  ?.copyWith(fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                hintText: '0.00',
                border: InputBorder.none,
              ),
              validator: (v) {
                final cents = parseToCents(v ?? '');
                if (cents == null) return 'Enter a valid amount';
                if (cents > 100000000) return 'Amount too large';
                return null;
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── Helpers ────────────────────────────────────────────────────────────────

class _LabelledField extends StatelessWidget {
  const _LabelledField({required this.label, this.child, this.trailing});

  final String label;
  final Widget? child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.grey[500],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: child ?? const SizedBox()),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) =>
      Divider(height: 1, color: Colors.grey[100], indent: 20, endIndent: 20);
}

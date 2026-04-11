import 'package:isar/isar.dart';

part 'expense.g.dart';

@collection
class Expense {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String serverId;

  @Index()
  late String userId;

  /// Amount stored as integer cents to avoid floating-point issues.
  late int amountCents;

  late String currency;

  /// References Category.serverId — nullable (uncategorised expense).
  @Index()
  String? categoryServerId;

  late String description;

  @Index()
  late DateTime date;

  late bool softDeleted;
  late DateTime updatedAt;

  /// List of Tag serverIds attached to this expense.
  List<String> tagServerIds = [];

  // ── Helpers ────────────────────────────────────────────────────────────────

  /// Dollar/euro/etc. decimal amount (cents ÷ 100).
  double get amountDecimal => amountCents / 100.0;

  /// True if this expense was logged today (local time).
  bool get isToday {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }
}

import 'package:isar/isar.dart';

part 'category.g.dart';

@collection
class Category {
  Id id = Isar.autoIncrement;

  /// UUID assigned by the backend (empty string until first sync).
  @Index(unique: true, replace: true)
  late String serverId;

  late String userId;
  late String name;
  late String emoji;
  late bool softDeleted;
  late DateTime updatedAt;
}

/// Default categories seeded on first launch.
final kDefaultCategories = [
  ('Food & Drink', '🍔'),
  ('Transport', '🚗'),
  ('Shopping', '🛍️'),
  ('Entertainment', '🎬'),
  ('Health', '💊'),
  ('Bills', '🧾'),
  ('Travel', '✈️'),
  ('Education', '📚'),
  ('Home', '🏠'),
  ('Other', '📦'),
];

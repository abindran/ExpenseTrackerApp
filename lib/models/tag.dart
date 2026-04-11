import 'package:isar/isar.dart';

part 'tag.g.dart';

@collection
class Tag {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String serverId;

  late String userId;
  late String name;
  late bool softDeleted;
  late DateTime updatedAt;
}

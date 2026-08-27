import 'package:objectbox/objectbox.dart';

/// One logged body-weight reading. [value] is stored exactly as entered,
/// in [unit] — never pre-converted — so historical entries stay faithful
/// to what the user actually typed even if their preferred display unit
/// changes later.
@Entity()
class WeightEntryEntity {
  @Id()
  int id;

  @Property(type: PropertyType.date)
  DateTime loggedAt;

  double value;

  /// 'kg' | 'lb'
  String unit;

  WeightEntryEntity({
    this.id = 0,
    required this.loggedAt,
    required this.value,
    required this.unit,
  });
}

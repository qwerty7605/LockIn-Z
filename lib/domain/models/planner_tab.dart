import 'outside_text.dart';

/// A tab of the user's own in a binder planner, such as "Thesis" or "Club":
/// a section with pages of its own, as the notes section has.
class PlannerTab {
  const PlannerTab({required this.id, required this.name, required this.color});

  /// The most tabs of their own a planner has, which fit beside its own
  /// four, and the longest name, which fits on a tab.
  static const most = 6;
  static const longestName = 12;

  final String id;
  final String name;

  /// 32-bit ARGB.
  final int color;

  PlannerTab copyWith({String? name, int? color}) =>
      PlannerTab(id: id, name: name ?? this.name, color: color ?? this.color);

  Map<String, Object> toJson() => {'id': id, 'name': name, 'color': color};

  /// Reads a saved tab; null if it can't be read.
  static PlannerTab? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final id = json['id'];
    final name = json['name'];
    final color = json['color'];
    if (id is! String || id.isEmpty || name is! String || color is! int) {
      return null;
    }
    return PlannerTab(id: id, name: firstPart(name, longestName), color: color);
  }

  @override
  bool operator ==(Object other) =>
      other is PlannerTab &&
      other.id == id &&
      other.name == name &&
      other.color == color;

  @override
  int get hashCode => Object.hash(id, name, color);
}

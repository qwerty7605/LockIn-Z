import 'package:flutter/foundation.dart';

import 'clean_text.dart';
import 'outside_values.dart';
import 'schedule_look.dart';

/// A design for schedules' pictures the user made from one of the app's,
/// and saved to use again.
@immutable
class OwnScheduleDesign {
  const OwnScheduleDesign({
    required this.id,
    required this.name,
    required this.design,
  });

  final String id;
  final String name;
  final ScheduleDesign design;

  /// The most the user can keep.
  static const most = 60;

  static const maxNameLength = 40;

  /// [name] on one line and not too long, or "My design" if it's blank.
  static String cleanName(String name) {
    final clean = cleanText(name, maxNameLength);
    return clean.isEmpty ? 'My design' : clean;
  }

  OwnScheduleDesign renamed(String name) =>
      OwnScheduleDesign(id: id, name: cleanName(name), design: design);

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'design': design.toJson(),
  };

  static OwnScheduleDesign? fromJson(Object? json) {
    if (json case {'id': final String id} when isId(id)) {
      final design = ScheduleDesign.fromJson(json['design']);
      if (design == null) return null;
      return OwnScheduleDesign(
        id: id,
        name: cleanName(json['name'] is String ? json['name']! as String : ''),
        design: design,
      );
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is OwnScheduleDesign &&
      other.id == id &&
      other.name == name &&
      other.design == design;

  @override
  int get hashCode => Object.hash(id, name, design);

  @override
  String toString() => 'OwnScheduleDesign($name)';
}

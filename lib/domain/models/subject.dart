import 'dart:math' as math;

/// Something the user studies, like Math or Biology, with a color that
/// marks it in the study timer, study time, planner and class schedule.
class Subject {
  const Subject({
    required this.id,
    required this.name,
    required this.color,
    this.code = '',
  });

  /// At most this many subjects.
  static const maxSubjects = 40;

  static const maxNameLength = 40;
  static const maxCodeLength = 20;

  /// Stays the same when the subject is renamed.
  final String id;
  final String name;

  /// 32-bit ARGB.
  final int color;

  /// The school's code for it, like "IT-133"; empty if none.
  final String code;

  Subject copyWith({String? name, int? color, String? code}) => Subject(
    id: id,
    name: name ?? this.name,
    color: color ?? this.color,
    code: code ?? this.code,
  );

  /// Whether [other] has the same name, color and code, not just the same
  /// ID.
  bool sameAs(Subject other) =>
      other.id == id &&
      other.name == name &&
      other.color == color &&
      other.code == code;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'color': color,
    if (code.isNotEmpty) 'code': code,
  };

  /// Reads [toJson]'s output; null for anything else.
  static Subject? fromJson(Object? json) {
    if (json
        case {
          'id': final String id,
          'name': final String name,
          'color': final int color,
        }
        when id.isNotEmpty) {
      return Subject(
        id: id,
        name: clean(name, maxNameLength, fallback: 'Untitled'),
        color: color,
        code: clean(
          json['code'] is String ? json['code']! as String : '',
          maxCodeLength,
        ),
      );
    }
    return null;
  }

  /// The subjects in [json], a list of [toJson]'s outputs; damaged ones and
  /// repeats are left out.
  static List<Subject> listFromJson(Object? json) {
    final subjects = <Subject>[];
    if (json is List<Object?>) {
      for (final entry in json) {
        final subject = fromJson(entry);
        if (subject != null && !subjects.contains(subject)) {
          subjects.add(subject);
        }
      }
    }
    return subjects.take(maxSubjects).toList();
  }

  /// [text] trimmed to at most [max] characters, or [fallback] if empty.
  static String clean(String text, int max, {String fallback = ''}) {
    final trimmed = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (trimmed.isEmpty) return fallback;
    return trimmed.substring(0, math.min(trimmed.length, max));
  }

  @override
  bool operator ==(Object other) => other is Subject && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Subject($id, $name)';
}

import '../../../domain/models/class_schedule.dart';

/// The looks a schedule's picture had, to go back to and forward again.
class LookHistory {
  static const _most = 100;

  final _before = <ScheduleLook>[];
  final _after = <ScheduleLook>[];
  String? _part;

  bool get canUndo => _before.isNotEmpty;
  bool get canRedo => _after.isNotEmpty;

  /// Notes that the look was [before] and changes now. Changes to the same
  /// [part] in a row, as while a slider moves or words are typed, are taken
  /// back together.
  void changed(ScheduleLook before, {String? part}) {
    _after.clear();
    if (part != null && part == _part && _before.isNotEmpty) return;
    _part = part;
    _before.add(before);
    if (_before.length > _most) _before.removeAt(0);
  }

  /// The next change is a new one, even to the same part.
  void endPart() => _part = null;

  /// The look before the one there's [now]; null if there's none.
  ScheduleLook? undo(ScheduleLook now) => _move(_before, _after, now);

  /// The look taken back last, from the one there's [now].
  ScheduleLook? redo(ScheduleLook now) => _move(_after, _before, now);

  ScheduleLook? _move(
    List<ScheduleLook> from,
    List<ScheduleLook> to,
    ScheduleLook now,
  ) {
    _part = null;
    if (from.isEmpty) return null;
    to.add(now);
    return from.removeLast();
  }

  void clear() {
    _before.clear();
    _after.clear();
    _part = null;
  }
}

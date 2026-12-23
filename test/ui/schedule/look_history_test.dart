import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/ui/schedule/view_models/look_history.dart';

void main() {
  late LookHistory history;
  late ScheduleLook look;

  setUp(() {
    history = LookHistory();
    look = const ScheduleLook();
  });

  void change(String note, {String? part}) {
    history.changed(look, part: part);
    look = look.copyWith(note: note);
  }

  test('goes back and forward again', () {
    expect((history.canUndo, history.canRedo), (false, false));
    expect(history.undo(look), isNull);
    change('a');
    change('b');
    look = history.undo(look)!;
    expect(look.note, 'a');
    look = history.undo(look)!;
    expect(look, const ScheduleLook());
    expect((history.canUndo, history.canRedo), (false, true));
    look = history.redo(look)!;
    look = history.redo(look)!;
    expect(look.note, 'b');
    expect(history.redo(look), isNull);

    // A change after going back takes the place of what came after.
    look = history.undo(look)!;
    change('c');
    expect(history.canRedo, isFalse);
    expect(history.undo(look)!.note, 'a');
  });

  test('takes changes to the same part back together', () {
    change('a');
    change('y', part: 'note');
    change('yo', part: 'note');
    change('you', part: 'note');
    look = history.undo(look)!;
    expect(look.note, 'a');

    // Not once the slider was let go, or something was undone between.
    change('b', part: 'note');
    history.endPart();
    change('c', part: 'note');
    look = history.undo(look)!;
    expect(look.note, 'b');
    change('d', part: 'note');
    expect(history.undo(look)!.note, 'b');
  });

  test('only keeps so many', () {
    for (var i = 0; i < 150; i++) {
      change('$i');
    }
    var steps = 0;
    while (history.canUndo) {
      look = history.undo(look)!;
      steps++;
    }
    expect(steps, 100);
    expect(look.note, '49');
  });
}

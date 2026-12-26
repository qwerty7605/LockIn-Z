import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/opened_file_repository.dart';
import 'package:lockin_z/domain/models/opened_file.dart';

import '../../helpers/opened_files.dart';

void main() {
  test('gives what other apps sent, first come first served', () async {
    final files = FakeOpenedFiles();
    final repository = OpenedFileRepository(files: files);
    var times = 0;
    final listening = repository.opened.listen((_) => times++);
    addTearDown(listening.cancel);
    expect(await repository.take(), isNull);

    files
      ..open(sentFile('/a.pdf', FileKind.pdf))
      ..open(sentFile('/b.jpg', FileKind.picture));
    await pumpEventQueue();
    expect(times, 2);
    expect((await repository.take())!.files.single.path, '/a.pdf');
    await repository.done();
    expect((await repository.take())!.files.single.path, '/b.jpg');
    await repository.done();
    expect(await repository.take(), isNull);
    expect(files.timesDone, 2);
  });

  test('puts pictures in the notebook that is open', () async {
    final repository = OpenedFileRepository(files: FakeOpenedFiles());
    final pictures = sentFile('/cache/1/a', FileKind.picture, name: 'b.jpg');
    final put = <String>[];
    PictureTaker into(String notebook) => (pictures) async {
      for (final (:path, :name) in pictures) {
        put.add('$notebook: $path, $name');
      }
    };
    // Nothing happens without one.
    await repository.putOnPage('biology', pictures.files);
    expect(repository.isOpen('biology'), isFalse);

    final (first, second) = (Object(), Object());
    repository
      ..openNotebook('biology', first, into('biology'))
      ..openNotebook('chemistry', second, into('chemistry'));
    await repository.putOnPage('biology', pictures.files);
    expect(put, ['biology: /cache/1/a, b.jpg']);

    // Opened again before the screen it was open in before was gone.
    repository
      ..openNotebook('biology', second, into('biology again'))
      ..closeNotebook('biology', first);
    expect(repository.isOpen('biology'), isTrue);
    await repository.putOnPage('biology', pictures.files);
    expect(put.last, 'biology again: /cache/1/a, b.jpg');
    repository.closeNotebook('biology', second);
    expect(repository.isOpen('biology'), isFalse);
    expect(repository.isOpen('chemistry'), isTrue);
  });

  test('knows which open notebook the user was in last', () {
    final repository = OpenedFileRepository(files: FakeOpenedFiles());
    expect(repository.inUse, isNull);
    final (first, second) = (Object(), Object());
    repository
      ..openNotebook('biology', first, (_) async {})
      ..openNotebook('chemistry', second, (_) async {});
    expect(repository.inUse, 'chemistry');

    repository.use('biology');
    expect(repository.inUse, 'biology');
    repository.closeNotebook('biology', first);
    expect(repository.inUse, 'chemistry');

    // One that's still opening can't take pictures yet.
    repository.use('physics');
    expect(repository.inUse, 'chemistry');
    repository
      ..openNotebook('physics', first, (_) async {})
      ..openNotebook('biology', first, (_) async {});
    expect(repository.inUse, 'physics');

    repository
      ..closeNotebook('physics', first)
      ..closeNotebook('biology', first)
      ..closeNotebook('chemistry', second);
    expect(repository.inUse, isNull);
  });
}

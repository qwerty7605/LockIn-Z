import '../../domain/models/opened_file.dart';
import '../services/opened_files.dart';

/// Puts pictures on the page in view of an open notebook.
typedef PictureTaker = Future<void> Function(
  List<({String path, String name})> pictures,
);

/// Files other apps open or share with this one, until they're where the
/// user wants them.
class OpenedFileRepository {
  OpenedFileRepository({OpenedFiles? files}) : _files = files ?? OpenedFiles();

  final OpenedFiles _files;

  /// The open notebooks that take pictures, by ID, each with who puts them
  /// there.
  final _takers = <String, (Object, PictureTaker)>{};

  /// Fires when another app sends files while this one runs. Take them with
  /// [take].
  Stream<void> get opened => _files.opened;

  /// The copies of the files sent first; null if there are none. Waits for
  /// them if they're still being copied, until [giveUp].
  Future<SentFiles?> take() => _files.take();

  /// Forgets the files that are still being copied.
  Future<void> giveUp() => _files.giveUp();

  /// Deletes the copies taken last.
  Future<void> done() => _files.done();

  /// Has [put] put pictures on the page in view of notebook [notebookId],
  /// which [owner] has open.
  void openNotebook(String notebookId, Object owner, PictureTaker put) =>
      _takers[notebookId] = (owner, put);

  /// Notebook [notebookId] isn't open any more, unless someone other than
  /// [owner] opened it since.
  void closeNotebook(String notebookId, Object owner) {
    if (_takers[notebookId]?.$1 == owner) _takers.remove(notebookId);
  }

  /// Whether notebook [notebookId] is open, with a page to put pictures on.
  bool isOpen(String notebookId) => _takers.containsKey(notebookId);

  /// Notes that the user is in notebook [notebookId] now, of those open side
  /// by side. It may still be opening.
  void use(String notebookId) => _used = notebookId;
  String? _used;

  /// The open notebook the user was in last; null if none is open.
  String? get inUse =>
      _takers.containsKey(_used) ? _used : _takers.keys.lastOrNull;

  /// Puts [pictures] on the page in view of notebook [notebookId], if it's
  /// open.
  Future<void> putOnPage(String notebookId, List<OpenedFile> pictures) async {
    final (_, put) = _takers[notebookId] ?? (null, null);
    await put?.call([
      for (final picture in pictures) (path: picture.path, name: picture.name),
    ]);
  }
}

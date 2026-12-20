import 'notebook.dart';

/// A notebook in Recently deleted.
class BinnedNotebook {
  const BinnedNotebook({required this.notebook, required this.deletedAt});

  /// How long a notebook stays before it's deleted for good.
  static const keptFor = Duration(days: 30);

  final Notebook notebook;
  final DateTime deletedAt;

  /// When it will be deleted for good.
  DateTime get deletesAt => deletedAt.add(keptFor);
}

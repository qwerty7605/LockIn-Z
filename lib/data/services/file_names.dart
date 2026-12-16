import '../../domain/models/notebook.dart';

/// [title] as the name of a file ending in [extension], such as
/// `Biology.pdf`. Characters some systems don't allow in names become
/// dashes.
String fileNameFor(String title, String extension) {
  var name = title.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '-').trim();
  // Leading dots hide files on some systems.
  name = name.replaceFirst(RegExp(r'^\.+'), '').trim();
  if (name.length > 100) name = name.substring(0, 100).trim();
  return '${name.isEmpty ? Notebook.defaultTitle : name}.$extension';
}

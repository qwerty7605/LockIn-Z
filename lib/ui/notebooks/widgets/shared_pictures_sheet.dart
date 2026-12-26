import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Where pictures shared from another app go.
enum PicturePlace {
  /// On the page in view, as pictures.
  page,

  /// Each becomes a page of a new notebook.
  newNotebook,

  /// Each becomes a page at the end of a notebook the user picks.
  notebook,
}

/// Asks where [count] pictures shared from another app go. The page in view
/// is one place if a notebook, called [open], is open. A [note] says what's
/// wrong with the others. Returns null if the user would rather not add them.
Future<PicturePlace?> showSharedPicturesSheet(
  BuildContext context, {
  required int count,
  required String? open,
  required bool hasNotebooks,
  String? note,
}) {
  final one = count == 1;
  final places = [
    if (open != null)
      (
        PicturePlace.page,
        LucideIcons.imagePlus,
        one ? 'Put it on this page' : 'Put them on this page',
        "In $open, the notebook that's open",
      ),
    (
      PicturePlace.newNotebook,
      LucideIcons.notebookPen,
      'Make a new notebook',
      one
          ? 'It becomes a page you can write on'
          : 'Each becomes a page you can write on',
    ),
    if (hasNotebooks)
      (
        PicturePlace.notebook,
        LucideIcons.filePlus2,
        one ? 'Add it to a notebook' : 'Add them to a notebook',
        one
            ? 'As a page at the end of the one you pick'
            : 'As pages at the end of the one you pick',
      ),
  ];
  return showModalBottomSheet<PicturePlace>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                one ? 'Add the picture' : 'Add $count pictures',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            if (note != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(note),
              ),
            for (final (place, icon, label, detail) in places)
              ListTile(
                leading: Icon(icon),
                title: Text(label),
                subtitle: Text(
                  detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => Navigator.pop(context, place),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
}

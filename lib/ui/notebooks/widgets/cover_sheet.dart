import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/library.dart';
import '../../../domain/models/notebook.dart';
import '../../../domain/models/picture_place.dart';
import '../../core/even.dart';
import '../../core/room_to_tap.dart';
import '../../core/sheet.dart';
import '../../core/themes/app_theme.dart';
import '../../crop/widgets/place_screen.dart';
import '../view_models/notebook_list_view_model.dart';
import 'notebook_card.dart';

/// Lets the user pick how [notebook]'s cover looks: a color or a photo.
Future<void> showCoverSheet(BuildContext context, Notebook notebook) {
  final viewModel = context.read<NotebookListViewModel>();
  return showSheet<void>(
    context,
    builder: (context) => ChangeNotifierProvider.value(
      value: viewModel,
      child: _CoverSheet(notebook: notebook),
    ),
  );
}

class _CoverSheet extends StatelessWidget {
  const _CoverSheet({required this.notebook});

  final Notebook notebook;

  /// The cover colors: the default look, then folders' soft colors.
  static const colors = [null, ...Folder.colors];

  /// Has the user pick a photo, then place it on the cover.
  Future<void> _choosePhoto(BuildContext context) async {
    final viewModel = context.read<NotebookListViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final String? path;
    try {
      path = await viewModel.chooseCoverPhoto();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stackTrace),
      );
      if (context.mounted) navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't open your pictures.")),
      );
      return;
    }
    if (path == null || !context.mounted) return;
    await _place(
      context,
      photo: () => viewModel.keepCoverPhoto(path!),
      from: PicturePlace.middle,
    );
  }

  /// Has the user place the cover photo that [photo] gives the ID of, going
  /// on [from] where it is. The cover changes only once they're done.
  Future<void> _place(
    BuildContext context, {
    required Future<String> Function() photo,
    required PicturePlace from,
  }) async {
    final viewModel = context.read<NotebookListViewModel>();
    final navigator = Navigator.of(context);
    final color = viewModel.library.coverOf(notebook.id).color;
    late final String id;
    late final String path;
    final place = await showPlaceScreen(
      context,
      title: 'Cover photo',
      place: from,
      shape: NotebookCover.shape,
      choices: (fill: 'Fill the cover', whole: 'Whole photo'),
      loadPicture: () async {
        id = await photo();
        path = await viewModel.findCover(id);
        return viewModel.openCover(id);
      },
      frame: (context, place) => NotebookCover(
        notebook: notebook,
        look: CoverLook(color: color, pictureId: id, place: place),
        picturePath: path,
      ),
    );
    if (place == null) return viewModel.forgetCoverPhoto();
    await viewModel.setCoverPhoto(notebook.id, id, place);
    if (context.mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<NotebookListViewModel>();
    final look = viewModel.library.coverOf(notebook.id);
    final photo = look.pictureId;
    // A photo that fills the cover hides its color.
    final showsColor = photo == null || look.place.whole;
    final scheme = Theme.of(context).colorScheme;
    final (from, to) = CoverColors.of(context).pairs.first;
    Widget row(IconData icon, String title, VoidCallback onTap) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      onTap: onTap,
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Change cover', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            EvenWrap(
              spacing: 12,
              children: [
                for (final color in colors)
                  Semantics(
                    button: true,
                    selected: showsColor && look.color == color,
                    label: color == null ? 'Default cover' : 'Cover color',
                    child: RoomToTap(
                      width: 44,
                      onTap: () => viewModel.setCoverColor(notebook.id, color),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: color == null ? null : Color(color),
                          gradient: color == null
                              ? LinearGradient(colors: [from, to])
                              : null,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: showsColor && look.color == color
                                ? scheme.primary
                                : scheme.outlineVariant,
                            width: showsColor && look.color == color ? 3 : 1,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (viewModel.canHaveCoverPhotos)
              row(
                LucideIcons.image,
                photo == null ? 'Choose a photo' : 'Choose another photo',
                () => _choosePhoto(context),
              ),
            if (photo != null) ...[
              row(
                LucideIcons.move,
                'Move and zoom the photo',
                () =>
                    _place(context, photo: () async => photo, from: look.place),
              ),
              row(LucideIcons.imageOff, 'Remove the photo', () {
                Navigator.pop(context);
                viewModel.removeCoverPhoto(notebook.id);
              }),
            ],
          ],
        ),
      ),
    );
  }
}

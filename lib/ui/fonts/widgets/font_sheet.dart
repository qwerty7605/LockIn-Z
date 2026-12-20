import 'package:file_selector/file_selector.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/font_repository.dart';
import '../../../domain/models/text_font.dart';
import '../view_models/fonts_view_model.dart';

/// Lets the user pick a font, with the one called [current] by its key
/// marked. Returns the key picked, which is null for the app's own font, or
/// null if they picked none.
Future<({String? key})?> showFontSheet(
  BuildContext context, {
  required String? current,
}) => showModalBottomSheet<({String? key})>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => ChangeNotifierProvider(
    create: (context) => FontsViewModel(context.read<FontRepository>()),
    child: _FontSheet(current: current),
  ),
);

/// The user's fonts first, then those to download, with a search and a
/// button to add a font file.
class _FontSheet extends StatelessWidget {
  const _FontSheet({required this.current});

  final String? current;

  Future<void> _download(BuildContext context, String name) async {
    final font = await context.read<FontsViewModel>().download(name);
    if (font != null && context.mounted) {
      Navigator.pop(context, (key: font.key));
    }
  }

  Future<void> _import(BuildContext context) async {
    final viewModel = context.read<FontsViewModel>();
    // Any file: phones don't agree on what kind of file a font is.
    final file = await openFile();
    if (file == null) return;
    final font = await viewModel.import(file.path);
    if (font != null && context.mounted) {
      Navigator.pop(context, (key: font.key));
    }
  }

  Future<void> _delete(BuildContext context, TextFont font) async {
    final viewModel = context.read<FontsViewModel>();
    final delete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${font.name}?'),
        content: const Text('Text in this font will change to Noto Sans.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (delete ?? false) await viewModel.delete(font);
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<FontsViewModel>();
    final theme = Theme.of(context);
    final fonts = viewModel.fonts;
    final offered = viewModel.offered;
    final search = viewModel.search;
    final known =
        fonts.any((font) => font.name.toLowerCase() == search.toLowerCase()) ||
        offered.values.any(
          (names) =>
              names.any((name) => name.toLowerCase() == search.toLowerCase()),
        );
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    return Padding(
      // Above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: 0.85,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Font', style: theme.textTheme.titleLarge),
                  ),
                  TextButton.icon(
                    icon: const Icon(LucideIcons.plus),
                    label: const Text('Add a font file'),
                    onPressed: () => _import(context),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Search fonts',
                  prefixIcon: Icon(LucideIcons.search),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                textInputAction: TextInputAction.search,
                onChanged: (value) => viewModel.search = value,
              ),
            ),
            if (viewModel.problem case final problem?)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  problem,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            Expanded(
              child: ListView(
                children: [
                  if (fonts.isNotEmpty || viewModel.showsAppFont)
                    heading('Your fonts'),
                  if (viewModel.showsAppFont)
                    ListTile(
                      title: const Text(
                        TextFont.appName,
                        style: TextStyle(
                          fontFamily: TextFont.appName,
                          fontSize: 20,
                        ),
                      ),
                      selected: current == null,
                      trailing: current == null
                          ? const Icon(LucideIcons.check)
                          : null,
                      onTap: () => Navigator.pop(context, (key: null)),
                    ),
                  for (final font in fonts)
                    ListTile(
                      title: Text(
                        font.name,
                        style: TextStyle(fontFamily: font.key, fontSize: 20),
                      ),
                      selected: font.key == current,
                      trailing: font.key == current
                          ? const Icon(LucideIcons.check)
                          : IconButton(
                              tooltip: 'Delete ${font.name}',
                              icon: const Icon(LucideIcons.trash2),
                              onPressed: () => _delete(context, font),
                            ),
                      onTap: () => Navigator.pop(context, (key: font.key)),
                    ),
                  for (final MapEntry(key: kind, value: names)
                      in offered.entries) ...[
                    heading('$kind · free to download'),
                    for (final name in names)
                      _OfferedFont(
                        key: ValueKey(name),
                        name: name,
                        onDownload: () => _download(context, name),
                      ),
                  ],
                  if (search.isNotEmpty && !known)
                    ListTile(
                      leading: const Icon(LucideIcons.download),
                      title: Text('Get "$search" from Google Fonts'),
                      subtitle: const Text(
                        'Has over a thousand more free fonts. Type the '
                        'whole name.',
                      ),
                      onTap: () => _download(context, search),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A font to download, its name shown in it once that small part is here.
class _OfferedFont extends StatefulWidget {
  const _OfferedFont({super.key, required this.name, required this.onDownload});

  final String name;
  final VoidCallback onDownload;

  @override
  State<_OfferedFont> createState() => _OfferedFontState();
}

class _OfferedFontState extends State<_OfferedFont> {
  late final Future<String?> _family = context.read<FontsViewModel>().preview(
    widget.name,
  );

  @override
  Widget build(BuildContext context) {
    final downloading = context.select<FontsViewModel, bool>(
      (viewModel) => viewModel.downloading == widget.name,
    );
    return ListTile(
      title: FutureBuilder(
        future: _family,
        builder: (context, family) => Text(
          widget.name,
          style: TextStyle(fontFamily: family.data, fontSize: 20),
        ),
      ),
      trailing: downloading
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(LucideIcons.download),
      onTap: widget.onDownload,
    );
  }
}

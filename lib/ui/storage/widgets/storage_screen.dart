import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/storage_use.dart';
import '../../../routing/routes.dart';
import '../../core/layout/window_size.dart';
import '../../core/screen_title.dart';
import '../../core/size_text.dart';
import '../view_models/storage_view_model.dart';

/// What takes up room on the device: what kinds of things, which notebooks,
/// and what can go without losing any notes.
class StorageScreen extends StatelessWidget {
  const StorageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<StorageViewModel>();
    final use = viewModel.use;
    return Scaffold(
      appBar: AppBar(
        title: const ScreenTitle('Storage'),
        bottom: viewModel.isBusy && use != null
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: use != null
          ? Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 700),
                child: _Use(viewModel: viewModel, use: use),
              ),
            )
          : Center(
              child: viewModel.hasError
                  ? const Padding(
                      padding: EdgeInsets.all(32),
                      child: Text("Couldn't measure what's kept."),
                    )
                  : const CircularProgressIndicator(),
            ),
    );
  }
}

class _Use extends StatelessWidget {
  const _Use({required this.viewModel, required this.use});

  final StorageViewModel viewModel;
  final StorageUse use;

  /// Less than this isn't worth deleting anything for.
  static const _worthIt = 1000 * 1000;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final device = deviceName(context);
    final deleted = use.notebooks.where((notebook) => notebook.isDeleted);
    final versions = use.of(StorageKind.versions);
    final offersVersions = versions >= _worthIt;
    final offersDeleted = use.deleted >= _worthIt;
    final offersShared = use.shared >= _worthIt;
    return ListView(
      padding:
          const EdgeInsets.only(top: 16, bottom: 24) +
          MediaQuery.paddingOf(context),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                sizeText(use.total),
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'What LockIn Z keeps on this $device',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              _PartsBar({
                for (final kind in StorageKind.values) kind: use.of(kind),
              }),
              const SizedBox(height: 8),
              for (final kind in StorageKind.values)
                if (use.of(kind) > 0) _PartRow(kind, use.of(kind)),
            ],
          ),
        ),
        if (offersVersions || offersDeleted || offersShared) ...[
          const _Heading('Make room'),
          if (offersVersions)
            _Offer(
              icon: LucideIcons.history,
              title: 'Old versions',
              text:
                  '${sizeText(versions)}. How your notebooks were before, for '
                  'going back in Version history.',
              action: 'Delete',
              onPressed: viewModel.isBusy
                  ? null
                  : () => _deleteVersions(context, viewModel),
            ),
          if (offersDeleted)
            _Offer(
              icon: LucideIcons.trash2,
              title: 'Recently deleted',
              text: switch (deleted.length) {
                1 =>
                  '${sizeText(use.deleted)}. The notebook there goes by '
                      'itself 30 days after you deleted it.',
                final count =>
                  '${sizeText(use.deleted)}. The $count notebooks there go by '
                      'themselves 30 days after you deleted them.',
              },
              action: 'Open',
              onPressed: viewModel.isBusy
                  ? null
                  : () async {
                      await context.push(Routes.binPath);
                      await viewModel.refresh();
                    },
            ),
          if (offersShared)
            _Offer(
              icon: LucideIcons.share2,
              title: 'Files made to share',
              text:
                  '${sizeText(use.shared)}. PDFs and notebook files you '
                  'already sent or saved somewhere.',
              action: 'Delete',
              onPressed: viewModel.isBusy
                  ? null
                  : () => _tell(context, viewModel.deleteShared()),
            ),
        ],
        if (use.notebooks.isNotEmpty) ...[
          const _Heading('Notebooks, biggest first'),
          for (final notebook in use.notebooks)
            _NotebookRow(viewModel: viewModel, notebook: notebook),
        ],
        if (use.copies > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
            child: Text(
              'Your backups, and copies of your PDFs, pictures and '
              "recordings, are in this $device's Documents folder, in "
              'LockIn Z. They take another ${sizeText(use.copies)}, and stay '
              'if you delete the app. You can delete them there with any '
              'files app: your notebooks keep their own, but a backup '
              "can't bring back files that are gone.",
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

/// Asks, then deletes the old versions of [notebook], or of all of them.
Future<void> _deleteVersions(
  BuildContext context,
  StorageViewModel viewModel, [
  NotebookStorage? notebook,
]) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        notebook == null
            ? 'Delete all old versions?'
            : 'Delete its old versions?',
      ),
      content: Text(
        notebook == null
            ? "Your notebooks stay as they are now, but you can't go back to "
                  'how they were before.'
            : '"${notebook.title}" stays as it is now, but you can\'t go back '
                  'to how it was before.',
      ),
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
  if (confirmed != true || !context.mounted) return;
  await _tell(context, viewModel.deleteVersions(notebook?.id));
}

/// Says how much room was made, once [freed] says so.
Future<void> _tell(BuildContext context, Future<int?> freed) async {
  final messenger = ScaffoldMessenger.of(context);
  final bytes = await freed;
  messenger.showSnackBar(
    SnackBar(
      content: Text(switch (bytes) {
        null => "Couldn't delete them.",
        < 1000 => 'Deleted.',
        _ => 'Deleted. That made ${sizeText(bytes)} of room.',
      }),
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

/// The name and color of each kind of thing. The colors are told apart by
/// color-blind eyes too in this order, on the light and the dark look.
extension on StorageKind {
  String get label => switch (this) {
    StorageKind.recordings => 'Recordings',
    StorageKind.pdfs => 'PDFs',
    StorageKind.pictures => 'Pictures',
    StorageKind.writing => 'Writing and typing',
    StorageKind.versions => 'Old versions',
    StorageKind.other => 'Everything else',
  };

  /// [label] in the middle of a sentence.
  String get inText => this == StorageKind.pdfs ? label : label.toLowerCase();

  Color color(ThemeData theme) {
    final dark = theme.brightness == Brightness.dark;
    return switch (this) {
      StorageKind.recordings => Color(dark ? 0xFF9F6FBA : 0xFF8E5BA8),
      StorageKind.pdfs => Color(dark ? 0xFFDD7540 : 0xFFE07A45),
      StorageKind.pictures => Color(dark ? 0xFF4488D2 : 0xFF3B7DC4),
      StorageKind.writing => Color(dark ? 0xFFCA9016 : 0xFFE0A526),
      StorageKind.versions => const Color(0xFF1A9E96),
      StorageKind.other => theme.colorScheme.outline,
    };
  }
}

/// How the room is shared out, as one bar. What each color is, and how much,
/// is in the list under it.
class _PartsBar extends StatelessWidget {
  const _PartsBar(this.sizes);

  final Map<StorageKind, int> sizes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = [
      for (final kind in StorageKind.values)
        if (sizes[kind] case final size? when size > 0) (kind, size),
    ];
    final total = shown.fold(0, (sum, part) => sum + part.$2);
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 12,
        child: Row(
          spacing: 2,
          children: [
            for (final (kind, size) in shown)
              Expanded(
                // Never so thin it can't be seen.
                flex: (1000 * size / total).ceil().clamp(6, 1000),
                child: ColoredBox(
                  color: kind.color(theme),
                  child: const SizedBox.expand(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A kind of thing and how much room it takes.
class _PartRow extends StatelessWidget {
  const _PartRow(this.kind, this.size);

  final StorageKind kind;
  final int size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: kind.color(theme),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(
                text: kind.label,
                children: [
                  if (kind == StorageKind.other)
                    TextSpan(
                      text: '\nCovers, stickers, the calendar, web search',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              style: theme.textTheme.bodyLarge,
            ),
          ),
          const SizedBox(width: 12),
          Text(sizeText(size), style: theme.textTheme.bodyLarge),
        ],
      ),
    );
  }
}

/// Something that can be deleted to make room, without losing notes.
class _Offer extends StatelessWidget {
  const _Offer({
    required this.icon,
    required this.title,
    required this.text,
    required this.action,
    required this.onPressed,
  });

  final IconData icon;
  final String title;
  final String text;
  final String action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(text),
    trailing: TextButton(onPressed: onPressed, child: Text(action)),
  );
}

class _NotebookRow extends StatelessWidget {
  const _NotebookRow({required this.viewModel, required this.notebook});

  final StorageViewModel viewModel;
  final NotebookStorage notebook;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kinds = StorageKind.values.where((kind) => notebook.of(kind) > 0);
    // What it's mostly made of.
    final main = kinds.isEmpty
        ? StorageKind.writing
        : kinds.reduce((a, b) => notebook.of(b) > notebook.of(a) ? b : a);
    return ListTile(
      leading: const Icon(LucideIcons.notebook),
      title: Text(notebook.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        notebook.isDeleted ? 'In Recently deleted' : 'Mostly ${main.inText}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Text(
        sizeText(notebook.total),
        style: theme.textTheme.bodyLarge,
      ),
      onTap: () => _open(context, kinds.toList()),
    );
  }

  Future<void> _open(BuildContext context, List<StorageKind> kinds) async {
    final action = await showModalBottomSheet<VoidCallback>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notebook.title,
                      style: Theme.of(sheet).textTheme.titleMedium,
                    ),
                    Text(sizeText(notebook.total)),
                    const SizedBox(height: 12),
                    _PartsBar(notebook.sizes),
                    const SizedBox(height: 8),
                    for (final kind in kinds) _PartRow(kind, notebook.of(kind)),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(LucideIcons.notebookText),
                title: Text(
                  notebook.isDeleted ? 'Open Recently deleted' : 'Open',
                ),
                subtitle: notebook.isDeleted
                    ? null
                    : const Text(
                        'To delete recordings, pictures or pages you no '
                        'longer need.',
                      ),
                onTap: () => Navigator.pop(sheet, () async {
                  await context.push(
                    notebook.isDeleted
                        ? Routes.binPath
                        : Routes.notebook(notebook.id),
                  );
                  await viewModel.refresh();
                }),
              ),
              if (notebook.of(StorageKind.versions) > 0)
                ListTile(
                  leading: const Icon(LucideIcons.history),
                  title: const Text('Delete its old versions'),
                  onTap: () => Navigator.pop(
                    sheet,
                    () => _deleteVersions(context, viewModel, notebook),
                  ),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (context.mounted) action?.call();
  }
}

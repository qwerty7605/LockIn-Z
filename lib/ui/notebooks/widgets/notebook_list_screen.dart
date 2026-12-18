import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../domain/models/drive_backup.dart';
import '../../../domain/models/notebook.dart';
import '../../../domain/models/notebook_file.dart';
import '../../../routing/routes.dart';
import '../../core/menu_label.dart';
import '../../core/themes/app_theme.dart';
import '../../core/layout/window_size.dart';
import '../../backup/widgets/drive_backup_problem.dart';
import '../view_models/notebook_list_view_model.dart';
import 'notebook_card.dart';
import 'notebook_dialogs.dart';

/// Home screen: the user's notebooks in a grid sized for phone or tablet.
/// Also imports the files other apps open with this one.
class NotebookListScreen extends StatefulWidget {
  const NotebookListScreen({super.key});

  @override
  State<NotebookListScreen> createState() => _NotebookListScreenState();
}

class _NotebookListScreenState extends State<NotebookListScreen> {
  late final NotebookListViewModel _viewModel = context.read();
  late final AppLifecycleListener _lifecycle;
  bool _openingFile = false;

  @override
  void initState() {
    super.initState();
    _viewModel.addListener(_openWaitingFile);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // The app may have been opened with a file.
      await _openWaitingFile();
      await _askFirstQuestions();
    });
    _lifecycle = AppLifecycleListener(onPause: _viewModel.appPaused);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _viewModel.removeListener(_openWaitingFile);
    super.dispose();
  }

  /// Imports the file another app opened with this one, if there's one.
  Future<void> _openWaitingFile() async {
    if (_openingFile || !mounted || !_viewModel.hasOpenedFile) return;
    _openingFile = true;
    try {
      final file = await _tryOrTell(
        context,
        _viewModel.takeOpenedFile,
        "Couldn't open the file.",
      );
      if (file == null || !mounted) return;
      // A notebook may be open over the list.
      context.go(Routes.notebooks);
      await _openNotebookFile(context, file.path, file.name);
    } finally {
      _openingFile = false;
    }
    // Another may have come meanwhile.
    await _openWaitingFile();
  }

  /// The first time the app opens, asks for what it uses on the device,
  /// then about Google Drive backup. Waits for the next time if a notebook
  /// from a file opened over the list.
  Future<void> _askFirstQuestions() async {
    if (!mounted) return;
    final router = GoRouter.of(context);
    bool isOnTop() => router.state.uri.path == Routes.notebooks;
    if (isOnTop() && await _viewModel.needsPermissions()) {
      await router.push<void>(Routes.permissionsPath);
      // It may keep files in the phone's folder now.
      unawaited(_viewModel.updatePhoneFolder());
    }
    if (isOnTop() && await _viewModel.takeDriveQuestion()) {
      router.go(Routes.driveBackupPath);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<NotebookListViewModel>();
    final isPhone = WindowSize.of(context) == WindowSize.compact;

    final Widget body;
    if (viewModel.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (viewModel.hasError) {
      body = const _Message(
        icon: LucideIcons.circleAlert,
        title: "Couldn't load your notebooks",
      );
    } else if (viewModel.notebooks.isEmpty) {
      body = const _Message(
        icon: LucideIcons.notebook,
        title: 'No notebooks yet',
        subtitle:
            'Tap New notebook to start writing, or import a PDF to write '
            'on it.',
      );
    } else {
      body = _NotebookGrid(notebooks: viewModel.notebooks, isPhone: isPhone);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('LockIn Z'),
        actions: [
          if (isPhone)
            IconButton(
              tooltip: 'Import PDF',
              onPressed: viewModel.isImporting
                  ? null
                  : () => _importPdf(context),
              icon: const Icon(LucideIcons.fileText),
            )
          else
            TextButton.icon(
              onPressed: viewModel.isImporting
                  ? null
                  : () => _importPdf(context),
              icon: const Icon(LucideIcons.fileText),
              label: const Text('Import PDF'),
            ),
          Builder(
            builder: (button) => PopupMenuButton<_ListAction>(
              tooltip: 'Menu',
              enabled: !viewModel.isImporting,
              onSelected: (action) => switch (action) {
                _ListAction.openNotebookFile => _pickNotebookFile(context),
                _ListAction.backUpEverything => _backUpEverything(
                  context,
                  _boundsOf(button),
                ),
                _ListAction.driveBackup => context.go(Routes.driveBackupPath),
                _ListAction.ai => context.go(Routes.aiPath),
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: _ListAction.openNotebookFile,
                  child: MenuLabel(
                    LucideIcons.folderOpen,
                    'Open notebook file',
                  ),
                ),
                PopupMenuItem(
                  value: _ListAction.backUpEverything,
                  enabled:
                      viewModel.notebooks.isNotEmpty && !viewModel.isExporting,
                  child: const MenuLabel(
                    LucideIcons.archive,
                    'Back up everything',
                  ),
                ),
                const PopupMenuItem(
                  value: _ListAction.driveBackup,
                  child: MenuLabel(
                    LucideIcons.cloudUpload,
                    'Google Drive backup',
                  ),
                ),
                const PopupMenuItem(
                  value: _ListAction.ai,
                  child: MenuLabel(LucideIcons.sparkles, 'AI for study tools'),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
        ],
        bottom:
            viewModel.isImporting ||
                viewModel.isExporting ||
                viewModel.isBackingUp
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: viewModel.offersBackup
          ? Column(
              children: [
                _BackupOffer(viewModel: viewModel),
                Expanded(child: body),
              ],
            )
          : body,
      // Phones get the compact button; tablets have room for a label.
      floatingActionButton: isPhone
          ? FloatingActionButton(
              tooltip: 'New notebook',
              onPressed: () => _createNotebook(context),
              child: const Icon(LucideIcons.plus),
            )
          : FloatingActionButton.extended(
              onPressed: () => _createNotebook(context),
              icon: const Icon(LucideIcons.plus),
              label: const Text('New notebook'),
            ),
    );
  }
}

enum _ListAction { openNotebookFile, backUpEverything, driveBackup, ai }

/// Offers to back up to Google Drive what changed, for users who asked to
/// be asked.
class _BackupOffer extends StatelessWidget {
  const _BackupOffer({required this.viewModel});

  final NotebookListViewModel viewModel;

  Future<void> _backUp(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    void tell(String message) =>
        messenger.showSnackBar(SnackBar(content: Text(message)));
    try {
      await viewModel.backUpNow();
      tell('Backed up to Google Drive.');
    } on DriveBackupException catch (error) {
      tell(driveBackupProblemText(error.problem));
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      tell("Couldn't back up to Google Drive.");
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialBanner(
      leading: const Icon(LucideIcons.cloudUpload),
      content: const Text(
        "Some of your changes aren't in your Google Drive backup yet.",
      ),
      actions: [
        TextButton(
          onPressed: viewModel.dismissBackupOffer,
          child: const Text('Not now'),
        ),
        TextButton(
          onPressed: () => _backUp(context),
          child: const Text('Back up'),
        ),
      ],
    );
  }
}

class _NotebookGrid extends StatelessWidget {
  const _NotebookGrid({required this.notebooks, required this.isPhone});

  final List<Notebook> notebooks;
  final bool isPhone;

  @override
  Widget build(BuildContext context) {
    final spacing = isPhone ? 12.0 : 24.0;
    const cardRatio = 0.72;
    return GridView.builder(
      // The bottom padding keeps the last row clear of the floating button.
      padding: EdgeInsets.fromLTRB(spacing, spacing, spacing, 96),
      gridDelegate: isPhone
          ? SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: spacing,
              crossAxisSpacing: spacing,
              childAspectRatio: cardRatio,
            )
          : SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 220,
              mainAxisSpacing: spacing,
              crossAxisSpacing: spacing,
              childAspectRatio: cardRatio,
            ),
      itemCount: notebooks.length,
      itemBuilder: (context, index) {
        final notebook = notebooks[index];
        return NotebookCard(
          key: ValueKey(notebook.id),
          notebook: notebook,
          onOpen: () => context.go(Routes.notebook(notebook.id)),
          onShare: (origin) => _shareNotebook(context, notebook, origin),
          onRename: () => _renameNotebook(context, notebook),
          onDelete: () => _deleteNotebook(context, notebook),
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.title, this.subtitle});

  final IconData icon;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 112,
              height: 112,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppTheme.blush, AppTheme.lilac],
                ),
              ),
              child: Icon(icon, size: 48, color: const Color(0xFF3B2449)),
            ),
            const SizedBox(height: 24),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (subtitle case final subtitle?) ...[
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> _createNotebook(BuildContext context) async {
  final viewModel = context.read<NotebookListViewModel>();
  final name = await showNotebookNameDialog(
    context,
    title: 'New notebook',
    confirmLabel: 'Create',
  );
  if (name == null || !context.mounted) return;
  final notebook = await _tryOrTell(
    context,
    () => viewModel.createNotebook(name),
    "Couldn't create the notebook.",
  );
  if (notebook != null && context.mounted) {
    context.go(Routes.notebook(notebook.id));
  }
}

const _pdfFiles = XTypeGroup(
  label: 'PDF',
  extensions: ['pdf'],
  mimeTypes: ['application/pdf'],
  uniformTypeIdentifiers: ['com.adobe.pdf'],
);

Future<void> _importPdf(BuildContext context) async {
  final viewModel = context.read<NotebookListViewModel>();
  final file = await _tryOrTell(
    context,
    () => openFile(acceptedTypeGroups: const [_pdfFiles]),
    "Couldn't open the file picker.",
  );
  if (file == null || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  var failed = false;
  final notebook = await _tryOrTell(
    context,
    () => viewModel.importPdf(file.path, fileName: file.name),
    "Couldn't import the PDF.",
    onError: () => failed = true,
  );
  if (failed) return;
  if (notebook == null) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          "${file.name} couldn't be opened. It may be damaged or locked "
          'with a password.',
        ),
      ),
    );
  } else if (context.mounted) {
    context.go(Routes.notebook(notebook.id));
  }
}

const _notebookFiles = XTypeGroup(
  label: 'LockIn Z notebooks',
  extensions: [NotebookFile.extension],
  mimeTypes: NotebookFile.mimeTypes,
  // iOS has no type for notebook files until the app declares one.
  uniformTypeIdentifiers: ['public.data'],
);

Future<void> _pickNotebookFile(BuildContext context) async {
  final file = await _tryOrTell(
    context,
    () => openFile(acceptedTypeGroups: const [_notebookFiles]),
    "Couldn't open the file picker.",
  );
  if (file == null || !context.mounted) return;
  await _openNotebookFile(context, file.path, file.name);
}

/// Imports the notebook file at [path], called [name], asking first what to
/// do with notebooks that are here already. Opens the notebook if it's one.
Future<void> _openNotebookFile(
  BuildContext context,
  String path,
  String name,
) async {
  final viewModel = context.read<NotebookListViewModel>();
  final messenger = ScaffoldMessenger.of(context);
  void tell(String message) =>
      messenger.showSnackBar(SnackBar(content: Text(message)));
  void explain(NotebookFileException error) => tell(switch (error.problem) {
    NotebookFileProblem.tooNew =>
      '$name was made with a newer version of LockIn Z. Update the app '
          'to open it.',
    NotebookFileProblem.unreadable =>
      "$name couldn't be opened. It may be damaged, or not a LockIn Z "
          'notebook file.',
  });

  final NotebookFileSummary summary;
  try {
    summary = await viewModel.readNotebookFile(path);
  } on NotebookFileException catch (error) {
    explain(error);
    return;
  } catch (error, stackTrace) {
    _report(error, stackTrace);
    tell("Couldn't open $name.");
    return;
  }
  if (summary.notebooks.isEmpty) {
    tell('$name has no notebooks in it.');
    return;
  }
  var existing = ExistingNotebooks.keepBoth;
  if (summary.existing.isNotEmpty) {
    if (!context.mounted) return;
    final choice = await askAboutExistingNotebooks(context, summary.existing);
    if (choice == null) return;
    existing = choice;
  }
  final List<Notebook> notebooks;
  try {
    notebooks = await viewModel.importNotebookFile(path, existing: existing);
  } on NotebookFileException catch (error) {
    explain(error);
    return;
  } catch (error, stackTrace) {
    _report(error, stackTrace);
    tell("Couldn't import $name.");
    return;
  }
  final count = notebooks.length == 1
      ? '1 notebook'
      : '${notebooks.length} notebooks';
  if (summary.hasSettings) {
    tell(
      summary.hasStickers
          ? 'Restored $count, your stickers, and your pen and color settings.'
          : 'Restored $count and your pen and color settings.',
    );
  } else if (notebooks case [final notebook] when context.mounted) {
    context.go(Routes.notebook(notebook.id));
  } else {
    tell('Imported $count.');
  }
}

/// Writes every notebook and the settings to a backup file, then shares it
/// from [origin], where the share sheet points on tablets.
Future<void> _backUpEverything(BuildContext context, Rect origin) async {
  final viewModel = context.read<NotebookListViewModel>();
  final path = await _tryOrTell(
    context,
    viewModel.backUpEverything,
    "Couldn't make the backup.",
  );
  if (path == null || !context.mounted) return;
  await _tryOrTell(
    context,
    () => SharePlus.instance.share(
      ShareParams(
        files: [XFile(path, mimeType: NotebookFile.mimeType)],
        subject: 'LockIn Z backup',
        sharePositionOrigin: origin,
      ),
    ),
    "Couldn't share the backup.",
  );
}

/// Where the widget of [context] is on the screen.
Rect _boundsOf(BuildContext context) {
  final box = context.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

Future<void> _renameNotebook(BuildContext context, Notebook notebook) async {
  final viewModel = context.read<NotebookListViewModel>();
  final name = await showNotebookNameDialog(
    context,
    title: 'Rename notebook',
    confirmLabel: 'Save',
    initialName: notebook.title,
  );
  if (name == null || !context.mounted) return;
  await _tryOrTell(
    context,
    () => viewModel.renameNotebook(notebook.id, name),
    "Couldn't rename the notebook.",
  );
}

Future<void> _shareNotebook(
  BuildContext context,
  Notebook notebook,
  Rect origin,
) async {
  final viewModel = context.read<NotebookListViewModel>();
  final path = await _tryOrTell(
    context,
    () => viewModel.exportNotebook(notebook.id),
    "Couldn't make the notebook file.",
  );
  if (path == null || !context.mounted) return;
  await _tryOrTell(
    context,
    () => SharePlus.instance.share(
      ShareParams(
        files: [XFile(path, mimeType: NotebookFile.mimeType)],
        subject: notebook.title,
        sharePositionOrigin: origin,
      ),
    ),
    "Couldn't share the notebook.",
  );
}

Future<void> _deleteNotebook(BuildContext context, Notebook notebook) async {
  final viewModel = context.read<NotebookListViewModel>();
  final confirmed = await confirmDeleteNotebook(context, notebook.title);
  if (!confirmed || !context.mounted) return;
  await _tryOrTell(
    context,
    () => viewModel.deleteNotebook(notebook.id),
    "Couldn't delete the notebook.",
  );
}

/// Runs [action]. If it fails, reports the error, shows [failureMessage],
/// calls [onError] and returns null.
Future<T?> _tryOrTell<T>(
  BuildContext context,
  Future<T> Function() action,
  String failureMessage, {
  VoidCallback? onError,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    return await action();
  } catch (error, stackTrace) {
    _report(error, stackTrace);
    messenger.showSnackBar(SnackBar(content: Text(failureMessage)));
    onError?.call();
    return null;
  }
}

void _report(Object error, StackTrace stackTrace) => FlutterError.reportError(
  FlutterErrorDetails(exception: error, stack: stackTrace),
);

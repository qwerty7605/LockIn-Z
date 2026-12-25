import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../domain/models/drive_backup.dart';
import '../../../domain/models/library.dart';
import '../../../domain/models/notebook.dart';
import '../../../domain/models/notebook_file.dart';
import '../../../routing/routes.dart';
import '../../core/screen_title.dart';
import '../../core/themes/app_theme.dart';
import '../../core/layout/window_size.dart';
import '../../backup/widgets/backup_questions.dart';
import '../../backup/widgets/drive_backup_problem.dart';
import '../../timer/widgets/study_timer.dart';
import '../view_models/notebook_list_view_model.dart';
import 'app_menu.dart';
import 'drag_to_folder.dart';
import 'folder_widgets.dart';
import 'new_notebook_sheet.dart';
import 'notebook_card.dart';
import 'planner_setup.dart';
import 'label_widgets.dart';
import 'notebook_dialogs.dart';

/// Home screen: the user's folders and notebooks in a grid sized for phone
/// or tablet.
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
  final _search = TextEditingController();
  bool _searching = false;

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
    _search.dispose();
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

  /// The first time the app opens, asks for what it uses on the device, then
  /// whether to bring back a backup from before it was installed, and about
  /// Google Drive backup. Waits for the next time if a notebook from a file
  /// opened over the list.
  Future<void> _askFirstQuestions() async {
    if (!mounted) return;
    final router = GoRouter.of(context);
    bool isOnTop() => router.state.uri.path == Routes.notebooks;
    if (isOnTop() && await _viewModel.needsPermissions()) {
      await router.push<void>(Routes.permissionsPath);
      // It may keep files in the phone's folder now.
      unawaited(_viewModel.updatePhoneFolder());
    }
    if (isOnTop()) {
      final earlier = await _viewModel.takeEarlierBackup();
      if (earlier != null && mounted && isOnTop()) {
        final bringBack = await askAboutEarlierBackup(context, earlier);
        if (!isOnTop()) return;
        if (bringBack) {
          // Going back leads here, not to a screen that wasn't opened.
          return unawaited(
            router.push(
              earlier.canRead
                  ? Routes.phoneRestorePath
                  : Routes.phoneRestorePickPath,
            ),
          );
        }
      }
    }
    if (isOnTop() && await _viewModel.takeDriveQuestion()) {
      unawaited(router.push(Routes.driveBackupPath));
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<NotebookListViewModel>();
    final isPhone = WindowSize.of(context) == WindowSize.compact;
    final folder = viewModel.folder;

    final Widget body;
    if (viewModel.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (viewModel.hasError) {
      body = const _Message(
        icon: LucideIcons.circleAlert,
        title: "Couldn't load your notebooks",
      );
    } else if (viewModel.isSearching) {
      final results = viewModel.searchResults;
      body =
          results.isEmpty &&
              viewModel.noteMatches.isEmpty &&
              viewModel.readingNotes == null
          ? _Message(
              icon: LucideIcons.searchX,
              title: 'Nothing found',
              subtitle: viewModel.handwritingUnread
                  ? "Some handwriting isn't searched yet: download its "
                        'language in a notebook, under More options → '
                        'Writing to text.'
                  : null,
            )
          : _LibraryGrid(
              folders: const [],
              notebooks: results,
              isPhone: isPhone,
              after: _noteMatchSlivers(context, viewModel, isPhone: isPhone),
            );
    } else if (viewModel.label case final label?) {
      final labelled = viewModel.labelledNotebooks;
      body = labelled.isEmpty
          ? _Message(
              icon: LucideIcons.tag,
              title: 'No notebooks labelled ${label.name}',
              subtitle: "Add it from a notebook's menu → Labels.",
            )
          : _LibraryGrid(
              folders: const [],
              notebooks: labelled,
              isPhone: isPhone,
            );
    } else if (viewModel.folders.isEmpty && viewModel.shownNotebooks.isEmpty) {
      body = folder == null
          ? const _Message(
              icon: LucideIcons.notebook,
              title: 'No notebooks yet',
              subtitle:
                  'Tap + to make a notebook or a folder, or to import a PDF '
                  'to write on.',
            )
          : const _Message(
              icon: LucideIcons.folderOpen,
              title: 'This folder is empty',
              subtitle: 'Tap + to make a notebook or a folder in it.',
            );
    } else {
      body = _LibraryGrid(
        folders: viewModel.folders,
        notebooks: viewModel.shownNotebooks,
        isPhone: isPhone,
        showsPath: folder != null && !_searching,
      );
    }

    final busy =
        viewModel.isImporting || viewModel.isExporting || viewModel.isBackingUp;
    final selecting = viewModel.isSelecting;
    return PopScope(
      // Back lets go of what's picked, leaves a search, then goes up a
      // folder, before leaving the app.
      canPop: folder == null && !_searching && !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (selecting) {
          viewModel.clearSelection();
        } else if (_searching) {
          _stopSearching();
        } else {
          viewModel.goUp();
        }
      },
      child: Scaffold(
        appBar: selecting
            ? _selectionBar(context, viewModel, isPhone: isPhone)
            : AppBar(
                leading: _searching || folder != null
                    ? IconButton(
                        tooltip: 'Back',
                        onPressed: _searching ? _stopSearching : viewModel.goUp,
                        icon: const Icon(LucideIcons.arrowLeft),
                      )
                    : Builder(
                        builder: (context) => IconButton(
                          tooltip: 'Menu',
                          icon: const Icon(LucideIcons.menu),
                          onPressed: viewModel.isImporting
                              ? null
                              : Scaffold.of(context).openDrawer,
                        ),
                      ),
                title: _searching
                    ? TextField(
                        controller: _search,
                        autofocus: true,
                        textInputAction: TextInputAction.search,
                        decoration: const InputDecoration(
                          hintText: 'Search notebooks and notes',
                          border: InputBorder.none,
                        ),
                        onChanged: viewModel.setSearch,
                      )
                    : folder == null
                    ? const ScreenTitle('LockIn Z')
                    : Text(folder.name),
                actions: [
                  if (!_searching) const StudyTimerButton(),
                  // Tablets have room to show the parts of the app by name; phones
                  // keep them in the menu, all but the planner.
                  if (!_searching && !isPhone) ...[
                    _PlaceButton(
                      icon: LucideIcons.calendarDays,
                      label: 'Planner',
                      onPressed: () => context.go(Routes.plannerPath),
                    ),
                    _PlaceButton(
                      icon: LucideIcons.chartColumn,
                      label: 'Study time',
                      onPressed: () => context.go(Routes.statsPath),
                    ),
                    _PlaceButton(
                      icon: LucideIcons.users,
                      label: 'Friends',
                      onPressed: () => context.go(Routes.friendsPath),
                    ),
                  ] else if (!_searching)
                    IconButton(
                      tooltip: 'Planner',
                      icon: const Icon(LucideIcons.calendarDays),
                      onPressed: () => context.go(Routes.plannerPath),
                    ),
                  if (!_searching)
                    IconButton(
                      tooltip: 'Search',
                      onPressed: () {
                        setState(() => _searching = true);
                        unawaited(viewModel.startSearching());
                      },
                      icon: const Icon(LucideIcons.search),
                    ),
                  PopupMenuButton<NotebookSort>(
                    tooltip: 'Sort',
                    icon: const Icon(LucideIcons.arrowUpDown),
                    initialValue: viewModel.library.sort,
                    onSelected: viewModel.setSort,
                    itemBuilder: (context) => [
                      for (final (sort, label) in const [
                        (NotebookSort.edited, 'Last edited'),
                        (NotebookSort.name, 'Name'),
                        (NotebookSort.created, 'Newest'),
                      ])
                        CheckedPopupMenuItem(
                          value: sort,
                          checked: viewModel.library.sort == sort,
                          child: Text(label),
                        ),
                    ],
                  ),
                  const SizedBox(width: 8),
                ],
                bottom: busy
                    ? const PreferredSize(
                        preferredSize: Size.fromHeight(4),
                        child: LinearProgressIndicator(),
                      )
                    : null,
              ),
        drawer: AppMenu(
          screen: context,
          backupFails: viewModel.phoneBackupFails,
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Column(
            children: [
              if (viewModel.offersBackup) _BackupOffer(viewModel: viewModel),
              if (!_searching && viewModel.library.labels.isNotEmpty)
                _LabelBar(viewModel: viewModel),
              if (folder != null && !_searching && viewModel.label == null)
                _FolderPath(viewModel: viewModel),
              Expanded(child: body),
            ],
          ),
        ),
        // Phones get the compact button; tablets have room for a label.
        floatingActionButton: selecting
            ? null
            : isPhone
            ? FloatingActionButton(
                tooltip: 'Create',
                onPressed: viewModel.isImporting
                    ? null
                    : () => _showCreateMenu(context),
                child: const Icon(LucideIcons.plus),
              )
            : FloatingActionButton.extended(
                onPressed: viewModel.isImporting
                    ? null
                    : () => _showCreateMenu(context),
                icon: const Icon(LucideIcons.plus),
                label: const Text('Create'),
              ),
      ),
    );
  }

  void _stopSearching() {
    _search.clear();
    _viewModel.setSearch('');
    setState(() => _searching = false);
  }

  /// The top bar while notebooks and folders are picked: how many, and
  /// what can be done with them.
  PreferredSizeWidget _selectionBar(
    BuildContext context,
    NotebookListViewModel viewModel, {
    required bool isPhone,
  }) {
    final count = viewModel.selectedCount;
    final notebooks = viewModel.selectedNotebooks;
    final oneNotebook = notebooks.length == 1 && count == 1
        ? viewModel.notebooks.where((n) => n.id == notebooks.single).firstOrNull
        : null;
    final actions = [
      (
        icon: LucideIcons.checkCheck,
        label: 'Select all',
        onPressed: viewModel.allSelected ? null : viewModel.selectAll,
      ),
      if (oneNotebook != null)
        (
          icon: LucideIcons.image,
          label: 'Change cover',
          onPressed: () {
            viewModel.clearSelection();
            showCoverSheet(context, oneNotebook);
          },
        ),
      (
        icon: LucideIcons.folderInput,
        label: 'Move to',
        onPressed: () => _moveSelected(context),
      ),
      (
        icon: LucideIcons.trash2,
        label: 'Delete',
        onPressed: () => _deleteSelected(context),
      ),
    ];
    return AppBar(
      leading: IconButton(
        tooltip: 'Stop selecting',
        onPressed: viewModel.clearSelection,
        icon: const Icon(LucideIcons.x),
      ),
      title: ScreenTitle('$count selected'),
      actions: [
        for (final (:icon, :label, :onPressed) in actions)
          // Tablets have room to name what each does.
          if (isPhone)
            IconButton(tooltip: label, onPressed: onPressed, icon: Icon(icon))
          else
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: TextButton.icon(
                onPressed: onPressed,
                icon: Icon(icon, size: 20),
                label: Text(label),
              ),
            ),
        const SizedBox(width: 8),
      ],
    );
  }
}

/// A part of the app, shown by name in a tablet's top bar.
class _PlaceButton extends StatelessWidget {
  const _PlaceButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 2),
    child: TextButton.icon(
      // Dark words, like the rest of the bar.
      style: TextButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      icon: Icon(icon),
      label: Text(label),
      onPressed: onPressed,
    ),
  );
}

/// The labels, to show the notebooks with one from every folder.
class _LabelBar extends StatelessWidget {
  const _LabelBar({required this.viewModel});

  final NotebookListViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final picked = viewModel.label?.id;
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          for (final label in viewModel.library.sortedLabels)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                avatar: Icon(LucideIcons.tag, color: Color(label.color)),
                label: Text(label.name),
                selected: label.id == picked,
                onSelected: (value) =>
                    viewModel.showLabel(value ? label.id : null),
              ),
            ),
        ],
      ),
    );
  }
}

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

/// Where the folder being shown is, from the home screen down. Tapping a
/// step goes there, and cards dragged onto one move there.
class _FolderPath extends StatelessWidget {
  const _FolderPath({required this.viewModel});

  final NotebookListViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final path = viewModel.path;
    final steps = <(String?, String)>[
      (null, 'Home'),
      for (final folder in path) (folder.id, folder.name),
    ];
    return Align(
      alignment: Alignment.centerLeft,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            for (final (index, (id, name)) in steps.indexed) ...[
              if (index > 0)
                Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              if (index == steps.length - 1)
                TextButton(
                  style: TextButton.styleFrom(
                    disabledForegroundColor: theme.colorScheme.onSurface,
                  ),
                  onPressed: null,
                  child: Text(name),
                )
              else
                DropPlace(
                  onDrop: () => _moveSelectedTo(context, id),
                  builder: (context, isOver) => TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: isOver
                          ? theme.colorScheme.primaryContainer
                          : null,
                      foregroundColor: isOver
                          ? theme.colorScheme.onPrimaryContainer
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    onPressed: () => viewModel.openFolder(id),
                    child: Text(name),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Folders first, then notebooks, in a grid sized for phone or tablet.
/// Holding one picks it, and dragging it on takes what's picked to a folder.
class _LibraryGrid extends StatefulWidget {
  const _LibraryGrid({
    required this.folders,
    required this.notebooks,
    required this.isPhone,
    this.showsPath = false,
    this.after = const [],
  });

  final List<Folder> folders;
  final List<Notebook> notebooks;
  final bool isPhone;

  /// Whether the way back to the home screen shows above it.
  final bool showsPath;

  /// What comes below the grid, as slivers.
  final List<Widget> after;

  @override
  State<_LibraryGrid> createState() => _LibraryGridState();
}

class _LibraryGridState extends State<_LibraryGrid> {
  bool _dragging = false;

  void _setDragging(bool value) {
    if (mounted) setState(() => _dragging = value);
  }

  /// [card], to hold and drag if there's a folder to drop it on. What's
  /// dragged is faint where it was.
  Widget _draggable({
    required Key key,
    required bool canDrag,
    required bool selected,
    required VoidCallback onHeld,
    required Widget pile,
    required Widget card,
  }) {
    if (!canDrag) return KeyedSubtree(key: key, child: card);
    return HoldToDrag(
      key: key,
      onHeld: onHeld,
      onDragging: _setDragging,
      pile: pile,
      child: AnimatedOpacity(
        opacity: _dragging && selected ? 0.4 : 1,
        duration: const Duration(milliseconds: 150),
        child: card,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final _LibraryGrid(:folders, :notebooks, :isPhone, :showsPath, :after) =
        widget;
    final viewModel = context.read<NotebookListViewModel>();
    final library = viewModel.library;
    final selecting = viewModel.isSelecting;
    final canDrag = folders.isNotEmpty || showsPath;
    final spacing = isPhone ? 12.0 : 24.0;
    const cardRatio = 0.72;
    final itemCount = folders.length + notebooks.length;
    return CustomScrollView(
      slivers: [
        if (itemCount > 0)
          SliverPadding(
            padding: EdgeInsets.all(spacing),
            sliver: SliverGrid.builder(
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
              itemCount: itemCount,
              itemBuilder: (context, index) {
                if (index < folders.length) {
                  final folder = folders[index];
                  final selected = viewModel.isFolderSelected(folder.id);
                  return _draggable(
                    key: ValueKey('folder ${folder.id}'),
                    canDrag: canDrag,
                    selected: selected,
                    onHeld: () => viewModel.pickFolder(folder.id),
                    pile: DragPile(viewModel: viewModel, folder: folder),
                    card: DropPlace(
                      // A folder doesn't go in itself.
                      takes: !selected,
                      onDrop: () => _moveSelectedTo(context, folder.id),
                      builder: (context, isOver) => FolderCard(
                        folder: folder,
                        notebookCount: viewModel.notebookCountIn(folder.id),
                        folderCount: library.foldersIn(folder.id).length,
                        onOpen: selecting
                            ? () => viewModel.toggleFolder(folder.id)
                            : () => viewModel.openFolder(folder.id),
                        onRename: () => _renameFolder(context, folder),
                        onColor: () => _recolorFolder(context, folder),
                        onMove: () => _moveFolder(context, folder),
                        onDelete: () => _deleteFolder(context, folder),
                        onSelect: () => viewModel.toggleFolder(folder.id),
                        canDrag: canDrag,
                        isUnderDrag: isOver,
                        selecting: selecting,
                        selected: selected,
                      ),
                    ),
                  );
                }
                final notebook = notebooks[index - folders.length];
                final selected = viewModel.isNotebookSelected(notebook.id);
                return _draggable(
                  key: ValueKey(notebook.id),
                  canDrag: canDrag,
                  selected: selected,
                  onHeld: () => viewModel.pickNotebook(notebook.id),
                  pile: DragPile(viewModel: viewModel, notebook: notebook),
                  card: NotebookCard(
                    notebook: notebook,
                    pinned: library.isPinned(notebook.id),
                    onOpen: selecting
                        ? () => viewModel.toggleNotebook(notebook.id)
                        : () => context.go(Routes.notebook(notebook.id)),
                    onSelect: () => viewModel.toggleNotebook(notebook.id),
                    canDrag: canDrag,
                    selecting: selecting,
                    selected: selected,
                    onShare: (origin) =>
                        _shareNotebook(context, notebook, origin),
                    onRename: () => _renameNotebook(context, notebook),
                    onMove: () => _moveNotebook(context, notebook),
                    onPin: () => _tryOrTell(
                      context,
                      () => viewModel.setPinned(
                        notebook.id,
                        !library.isPinned(notebook.id),
                      ),
                      "Couldn't pin the notebook.",
                    ),
                    onDelete: () => _deleteNotebook(context, notebook),
                    onLabels: () => showNotebookLabels(context, notebook),
                    onCover: () => showCoverSheet(context, notebook),
                    labels: library.labelsOf(notebook.id),
                    cover: library.coverOf(notebook.id),
                    coverPicturePath: switch (library
                        .coverOf(notebook.id)
                        .pictureId) {
                      final id? => viewModel.coverPath(id),
                      null => null,
                    },
                  ),
                );
              },
            ),
          ),
        ...after,
        // Keeps the end clear of the floating button.
        SliverToBoxAdapter(
          child: SizedBox(height: 96 + MediaQuery.paddingOf(context).bottom),
        ),
      ],
    );
  }
}

/// Pages whose words have what's searched for, under the notebooks found
/// by name.
List<Widget> _noteMatchSlivers(
  BuildContext context,
  NotebookListViewModel viewModel, {
  required bool isPhone,
}) {
  final theme = Theme.of(context);
  final matches = viewModel.noteMatches;
  final reading = viewModel.readingNotes;
  final side = isPhone ? 12.0 : 24.0;
  return [
    SliverPadding(
      padding: EdgeInsets.fromLTRB(side, 8, side, 4),
      sliver: SliverToBoxAdapter(
        child: Text('In your notes', style: theme.textTheme.titleMedium),
      ),
    ),
    if (reading != null)
      SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: side, vertical: 8),
        sliver: SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                reading.total == 0
                    ? 'Getting your notes ready to search…'
                    : 'Reading your notes: page ${reading.done + 1} of '
                          '${reading.total}',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: reading.total == 0 ? null : reading.done / reading.total,
              ),
            ],
          ),
        ),
      )
    else if (matches.isEmpty)
      SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: side, vertical: 8),
        sliver: SliverToBoxAdapter(
          child: Text(
            'No pages with that.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    SliverList.builder(
      itemCount: matches.length,
      itemBuilder: (context, index) {
        final match = matches[index];
        return ListTile(
          contentPadding: EdgeInsets.symmetric(horizontal: side),
          leading: const Icon(LucideIcons.fileText),
          title: Text('${match.notebookTitle} · page ${match.pageIndex + 1}'),
          subtitle: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: match.before),
                TextSpan(
                  text: match.match,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    backgroundColor: theme.colorScheme.primaryContainer,
                  ),
                ),
                TextSpan(text: match.after),
              ],
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () =>
              context.go(Routes.notebookAt(match.notebookId, match.pageIndex)),
        );
      },
    ),
    if (viewModel.handwritingUnread && reading == null)
      SliverPadding(
        padding: EdgeInsets.fromLTRB(side, 8, side, 0),
        sliver: SliverToBoxAdapter(
          child: Text(
            "Some handwriting isn't searched yet: download its language in "
            'a notebook, under More options → Writing to text.',
            style: theme.textTheme.bodySmall,
          ),
        ),
      ),
  ];
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.title, this.subtitle});

  final IconData icon;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final covers = CoverColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [covers.pairs[1].$1, covers.pairs[1].$2],
                ),
              ),
              child: Icon(icon, size: 48, color: covers.ink),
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
  final start = await viewModel.notebookStart();
  final designs = await viewModel.designs();
  if (!context.mounted) return;
  final created = await showNewNotebookSheet(
    context,
    start: start,
    designs: designs,
    loadDesign: viewModel.designContent,
  );
  if (created == null || !context.mounted) return;
  final notebook = await _tryOrTell(
    context,
    () => viewModel.createNotebook(created.name, start: created.start),
    "Couldn't create the notebook.",
  );
  if (notebook != null && context.mounted) {
    context.go(Routes.notebook(notebook.id));
  }
}

Future<void> _createPlanner(BuildContext context) async {
  final viewModel = context.read<NotebookListViewModel>();
  final setup = await showPlannerSetup(
    context,
    today: DateTime.now(),
    // Tablets show two pages side by side.
    spreads: WindowSize.of(context) != WindowSize.compact,
  );
  if (setup == null || !context.mounted) return;
  final notebook = await _tryOrTell(
    context,
    () => viewModel.createPlanner(setup.title, setup.pages),
    "Couldn't create the planner.",
  );
  if (notebook != null && context.mounted) {
    context.go(Routes.notebook(notebook.id));
  }
}

enum _CreateAction { notebook, planner, folder, pdf, scan, notebookFile }

/// What the + button makes: a notebook, a folder, or a notebook from a PDF,
/// photos or a notebook file, in the folder being shown.
Future<void> _showCreateMenu(BuildContext context) async {
  final action = await showModalBottomSheet<_CreateAction>(
    context: context,
    showDragHandle: true,
    // As high as the choices need: they'd be cut off at half the screen.
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => SafeArea(
      // Phones on their side may not fit every choice.
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (action, icon, label, detail) in const [
              (
                _CreateAction.notebook,
                LucideIcons.notebookPen,
                'New notebook',
                'Blank pages to write on',
              ),
              (
                _CreateAction.planner,
                LucideIcons.calendarDays,
                'New planner',
                'Year, month and week pages that fill in by themselves',
              ),
              (
                _CreateAction.folder,
                LucideIcons.folderPlus,
                'New folder',
                'To keep notebooks together',
              ),
              (
                _CreateAction.pdf,
                LucideIcons.fileText,
                'Import PDF',
                'Write on a PDF',
              ),
              (
                _CreateAction.scan,
                LucideIcons.scanText,
                'Scan pages',
                'Turn photos of handouts and notes into pages',
              ),
              (
                _CreateAction.notebookFile,
                LucideIcons.folderOpen,
                'Open notebook file',
                'A shared notebook or a backup',
              ),
            ])
              ListTile(
                leading: Icon(icon),
                title: Text(label),
                subtitle: Text(detail),
                onTap: () => Navigator.pop(context, action),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case _CreateAction.notebook:
      await _createNotebook(context);
    case _CreateAction.planner:
      await _createPlanner(context);
    case _CreateAction.folder:
      await _createFolder(context);
    case _CreateAction.pdf:
      await _importPdf(context);
    case _CreateAction.scan:
      await _scanPages(context);
    case _CreateAction.notebookFile:
      await _pickNotebookFile(context);
  }
}

/// Lets the user photograph pages, which then open as a new notebook.
Future<void> _scanPages(BuildContext context) async {
  final viewModel = context.read<NotebookListViewModel>();
  final router = GoRouter.of(context);
  await _tryOrTell(context, viewModel.startScan, "Couldn't start.");
  unawaited(router.push(Routes.scanPath));
}

Future<void> _createFolder(BuildContext context) async {
  final viewModel = context.read<NotebookListViewModel>();
  final name = await showNotebookNameDialog(
    context,
    title: 'New folder',
    confirmLabel: 'Create',
    hint: Folder.defaultName,
  );
  if (name == null || !context.mounted) return;
  await _tryOrTell(
    context,
    () => viewModel.createFolder(name),
    "Couldn't create the folder.",
  );
}

Future<void> _renameFolder(BuildContext context, Folder folder) async {
  final viewModel = context.read<NotebookListViewModel>();
  final name = await showNotebookNameDialog(
    context,
    title: 'Rename folder',
    confirmLabel: 'Save',
    initialName: folder.name,
    hint: Folder.defaultName,
  );
  if (name == null || !context.mounted) return;
  await _tryOrTell(
    context,
    () => viewModel.renameFolder(folder.id, name),
    "Couldn't rename the folder.",
  );
}

Future<void> _recolorFolder(BuildContext context, Folder folder) async {
  final viewModel = context.read<NotebookListViewModel>();
  final color = await pickFolderColor(context, current: folder.shownColor);
  if (color == null || !context.mounted) return;
  await _tryOrTell(
    context,
    () => viewModel.setFolderColor(folder.id, color),
    "Couldn't change the folder's color.",
  );
}

Future<void> _moveFolder(BuildContext context, Folder folder) async {
  final viewModel = context.read<NotebookListViewModel>();
  final target = await pickMoveTarget(
    context,
    library: viewModel.library,
    from: MoveTarget.of(folder.parentId),
    moving: {folder.id},
  );
  if (target == null || !context.mounted) return;
  await _tryOrTell(
    context,
    () => viewModel.moveFolder(folder.id, target.folderId),
    "Couldn't move the folder.",
  );
}

Future<void> _deleteFolder(BuildContext context, Folder folder) async {
  final viewModel = context.read<NotebookListViewModel>();
  final parent = viewModel.library.folders[folder.parentId];
  final confirmed = await confirmDeleteFolder(
    context,
    name: folder.name,
    movesTo: parent == null ? 'Home' : '"${parent.name}"',
  );
  if (!confirmed || !context.mounted) return;
  await _tryOrTell(
    context,
    () => viewModel.deleteFolder(folder.id),
    "Couldn't delete the folder.",
  );
}

Future<void> _moveNotebook(BuildContext context, Notebook notebook) async {
  final viewModel = context.read<NotebookListViewModel>();
  final target = await pickMoveTarget(
    context,
    library: viewModel.library,
    from: MoveTarget.of(viewModel.library.folderOf(notebook.id)),
  );
  if (target == null || !context.mounted) return;
  await _tryOrTell(
    context,
    () => viewModel.moveNotebook(notebook.id, target.folderId),
    "Couldn't move the notebook.",
  );
}

/// Moves the notebooks and folders picked, to where the user says.
Future<void> _moveSelected(BuildContext context) async {
  final viewModel = context.read<NotebookListViewModel>();
  final target = await pickMoveTarget(
    context,
    library: viewModel.library,
    from: switch (viewModel.selectedFrom) {
      (:final folderId) => MoveTarget.of(folderId),
      null => null,
    },
    moving: viewModel.selectedFolders,
  );
  if (target == null || !context.mounted) return;
  await _moveSelectedTo(context, target.folderId);
}

/// Moves the notebooks and folders picked into [folderId], or to the home
/// screen for null, with Undo.
Future<void> _moveSelectedTo(BuildContext context, String? folderId) async {
  final viewModel = context.read<NotebookListViewModel>();
  final messenger = ScaffoldMessenger.of(context);
  final count = viewModel.selectedCount;
  final place = viewModel.library.folders[folderId]?.name ?? 'Home';
  final were = await _tryOrTell(
    context,
    () => viewModel.moveSelected(folderId),
    count == 1 ? "Couldn't move it." : "Couldn't move them.",
  );
  if (were == null) return;
  String some(int count, String one) =>
      count == 1 ? '1 $one' : '$count ${one}s';
  final what = [
    if (were.folders.length case final folders when folders > 0)
      some(folders, 'folder'),
    if (were.notebooks.length case final notebooks when notebooks > 0)
      some(notebooks, 'notebook'),
  ].join(' and ');
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('Moved $what to $place.'),
        persist: false,
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => viewModel.putBack(were),
        ),
      ),
    );
}

/// Deletes the notebooks and folders picked: notebooks go to Recently
/// deleted, with Undo; folders are asked about first, as what's in them
/// stays.
Future<void> _deleteSelected(BuildContext context) async {
  final viewModel = context.read<NotebookListViewModel>();
  final messenger = ScaffoldMessenger.of(context);
  final folders = viewModel.selectedFolders.length;
  if (folders > 0) {
    final parent = viewModel.folder;
    final confirmed = await confirmDeleteFolders(
      context,
      folders: folders,
      notebooks: viewModel.selectedNotebooks.length,
      movesTo: parent == null ? 'Home' : '"${parent.name}"',
    );
    if (!confirmed || !context.mounted) return;
  }
  final binned = await _tryOrTell(
    context,
    viewModel.deleteSelected,
    "Couldn't delete them.",
  );
  if (binned == null || binned.isEmpty) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        binned.length == 1
            ? 'Moved 1 notebook to Recently deleted.'
            : 'Moved ${binned.length} notebooks to Recently deleted.',
      ),
      persist: false,
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => viewModel.restoreAllFromBin(binned),
      ),
    ),
  );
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
  if (summary.filesElsewhere > 0) {
    if (!context.mounted) return;
    switch (await askAboutFilesElsewhere(context, summary.filesElsewhere)) {
      case FilesElsewhere.bringBack:
        if (context.mounted) {
          unawaited(context.push(Routes.phoneRestorePath));
        }
        return;
      case FilesElsewhere.leaveOut:
        break;
      case null:
        return;
    }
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
          ? 'Restored $count, your stickers, and your planner, folders and '
                'settings.'
          : 'Restored $count and your planner, folders and settings.',
    );
  } else if (notebooks case [final notebook] when context.mounted) {
    context.go(Routes.notebook(notebook.id));
  } else {
    tell('Imported $count.');
  }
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
  final messenger = ScaffoldMessenger.of(context);
  final moved = await _tryOrTell(context, () async {
    await viewModel.moveToBin(notebook.id);
    return true;
  }, "Couldn't delete the notebook.");
  if (moved != true) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text('Moved "${notebook.title}" to Recently deleted.'),
      // Goes away by itself, Undo button and all.
      persist: false,
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => viewModel.restoreFromBin(notebook.id),
      ),
    ),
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

import 'dart:async';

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
import '../../core/guide.dart';
import '../../core/keyboard.dart';
import '../../core/scan_reading_progress.dart';
import '../../core/screen_title.dart';
import '../../core/themes/app_theme.dart';
import '../../core/try_or_tell.dart';
import '../../core/while_on_screen.dart';
import '../../core/layout/window_size.dart';
import '../../core/sheet.dart';
import '../../backup/widgets/backup_questions.dart';
import '../../backup/widgets/drive_backup_problem.dart';
import '../../handwriting/widgets/handwriting_sheet.dart';
import '../../timer/widgets/study_timer.dart';
import '../view_models/notebook_list_view_model.dart';
import 'app_menu.dart';
import 'cover_sheet.dart';
import 'drag_to_folder.dart';
import 'folder_widgets.dart';
import 'home_guide.dart';
import 'import_files.dart';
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
  bool _openingFiles = false;
  final _search = TextEditingController();
  bool _searching = false;

  /// Keeps the search box when the bar around it gets a progress bar. A new
  /// one would take the keyboard, even from under a notebook that opened.
  final _searchBox = GlobalKey();

  final _scaffold = GlobalKey<ScaffoldState>();
  bool _isMenuOpen = false;

  /// Where the things are that the guide lights, and whether it has to wait:
  /// for the first questions, or because it shows already.
  final _spots = GuideSpots();
  bool _guideWaits = true;

  @override
  void initState() {
    super.initState();
    _viewModel
      ..addListener(_openWaitingFiles)
      ..addListener(_showAround);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        // The app may have been opened with a file.
        await _openWaitingFiles();
        await _askFirstQuestions();
      } finally {
        _guideWaits = false;
      }
      await _showAround();
    });
    _lifecycle = AppLifecycleListener(onPause: _viewModel.appPaused);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _search.dispose();
    _viewModel
      ..removeListener(_openWaitingFiles)
      ..removeListener(_showAround);
    super.dispose();
  }

  /// Opens the files another app sent, if there are any.
  Future<void> _openWaitingFiles() async {
    if (_openingFiles || !mounted || !_viewModel.hasOpenedFiles) return;
    _openingFiles = true;
    // What was said before, such as about the last file, is over.
    ScaffoldMessenger.of(context).clearSnackBars();
    try {
      // More may come meanwhile.
      while (mounted && _viewModel.hasOpenedFiles) {
        await openSentFiles(context);
      }
    } finally {
      _openingFiles = false;
    }
  }

  /// The first time the app opens, asks for what it uses on the device, then
  /// whether to bring back a backup from before it was installed, and about
  /// Google Drive backup. If there's nothing in the list then, a notebook to
  /// try things in goes there. Waits for the next time if a notebook from a
  /// file opened over the list.
  Future<void> _askFirstQuestions() async {
    if (!mounted) return;
    final router = GoRouter.of(context);
    bool isOnTop() => router.state.uri.path == Routes.notebooks;
    if (isOnTop() && await _viewModel.needsPermissions()) {
      await _viewModel.appIsNew();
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
          await _visit(
            router,
            earlier.canRead
                ? Routes.phoneRestorePath
                : Routes.phoneRestorePickPath,
          );
          return _viewModel.addPracticeNotebook();
        }
      }
    }
    if (isOnTop() && await _viewModel.takeDriveQuestion()) {
      await _visit(router, Routes.driveBackupPath);
    }
    if (isOnTop()) await _viewModel.addPracticeNotebook();
  }

  /// Shows the user around when the app is new, or when Help was asked to,
  /// once there's nothing in front of the list.
  Future<void> _showAround() async {
    if (_guideWaits || !_viewModel.isGuideDue || !mounted) return;
    if (_isMenuOpen || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    _guideWaits = true;
    try {
      final practice = await _viewModel.practiceNotebookId();
      if (!mounted) return;
      Notebook? lit() => _viewModel.shownNotebooks.firstOrNull;
      final sawAll = await showGuide(
        context,
        spots: _spots,
        steps: homeGuide(
          // It may not be in the list yet.
          isPractice: practice != null && (lit()?.id ?? practice) == practice,
          openNotebook: () {
            if (lit() case final notebook? when mounted) {
              _open(context, Routes.notebook(notebook.id));
            }
          },
        ),
        take: _viewModel.takeGuide,
      );
      if (sawAll == false) await _viewModel.skipGuide();
    } finally {
      _guideWaits = false;
    }
  }

  /// Opens [path] over the list, and waits until the list is in front again.
  /// Waiting for [GoRouter.push] isn't enough: it never ends for pages left
  /// with [GoRouter.go], such as the question about Google Drive.
  static Future<void> _visit(GoRouter router, String path) async {
    final back = Completer<void>();
    var isAway = false;
    void look() {
      if (router.state.uri.path != Routes.notebooks) {
        isAway = true;
      } else if (isAway && !back.isCompleted) {
        back.complete();
      }
    }

    router.routerDelegate.addListener(look);
    unawaited(router.push(path));
    await back.future;
    router.routerDelegate.removeListener(look);
  }

  @override
  Widget build(BuildContext context) => WhileOnScreen(
    onChanged: (isOnScreen) {
      if (isOnScreen) unawaited(_showAround());
    },
    child: GuideScope(spots: _spots, child: _screen(context)),
  );

  Widget _screen(BuildContext context) {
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
              viewModel.readingNotes == null &&
              viewModel.readingScans == null
          ? _Message(
              icon: LucideIcons.searchX,
              title: 'Nothing found',
              subtitle: viewModel.handwritingUnread
                  ? "Handwriting isn't searched yet."
                  : null,
              action: viewModel.handwritingUnread
                  ? TextButton(
                      onPressed: () => _searchHandwriting(context, viewModel),
                      child: const Text('Search it'),
                    )
                  : null,
            )
          : _LibraryGrid(
              folders: const [],
              notebooks: results,
              isPhone: isPhone,
              after: _noteMatchSlivers(context, viewModel),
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
      // Back closes the menu, lets go of what's picked, leaves a search, then
      // goes up a folder, before leaving the app. Android 16 asks before Back
      // is used whether the app wants it, and Flutter doesn't say so for a
      // drawer by itself.
      canPop: folder == null && !_searching && !selecting && !_isMenuOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_isMenuOpen) {
          _scaffold.currentState?.closeDrawer();
        } else if (selecting) {
          viewModel.clearSelection();
        } else if (_searching) {
          _stopSearching();
        } else {
          viewModel.goUp();
        }
      },
      child: Scaffold(
        key: _scaffold,
        onDrawerChanged: (isOpen) => setState(() => _isMenuOpen = isOpen),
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
                        builder: (context) => Center(
                          child: GuideSpot(
                            HomeSpot.menu,
                            child: IconButton(
                              tooltip: 'Menu',
                              icon: const Icon(LucideIcons.menu),
                              onPressed: viewModel.isImporting
                                  ? null
                                  : Scaffold.of(context).openDrawer,
                            ),
                          ),
                        ),
                      ),
                title: _searching
                    ? WhileOnScreen(
                        key: _searchBox,
                        onChanged: viewModel.setSearchShows,
                        child: TextField(
                          controller: _search,
                          autofocus: true,
                          textInputAction: TextInputAction.search,
                          decoration: const InputDecoration(
                            hintText: 'Search notebooks and notes',
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                          ),
                          onChanged: viewModel.setSearch,
                        ),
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
                      label: 'Calendar',
                      onPressed: () => context.go(Routes.plannerPath),
                    ),
                    _PlaceButton(
                      icon: LucideIcons.chartColumn,
                      label: 'Time studied',
                      onPressed: () => context.go(Routes.statsPath),
                    ),
                    _PlaceButton(
                      icon: LucideIcons.users,
                      label: 'Friends',
                      onPressed: () => context.go(Routes.friendsPath),
                    ),
                  ] else if (!_searching)
                    IconButton(
                      tooltip: 'Calendar',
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
              if (viewModel.isSearching)
                _ScansBeingRead(viewModel.readingScans),
            ],
          ),
        ),
        // Phones get the compact button; tablets have room for a label. It
        // would cover what's found.
        floatingActionButton: selecting || _searching
            ? null
            : GuideSpot(
                HomeSpot.create,
                child: isPhone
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
      if (notebooks.length == 2 && count == 2)
        (
          icon: LucideIcons.columns2,
          label: 'Open both',
          onPressed: () {
            final [first, second] = [...notebooks];
            viewModel.clearSelection();
            context.go(Routes.notebook(first, beside: second));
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

/// The labels, to show the notebooks with one from every folder, and a way
/// to edit them.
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
        padding: EdgeInsets.symmetric(
          horizontal: sideMargin(context),
          vertical: 6,
        ),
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
          ActionChip(
            avatar: const Icon(LucideIcons.pencil),
            label: const Text('Edit'),
            tooltip: 'Rename, recolor or delete labels',
            onPressed: () => showLabelEditor(context),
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
      reportError(error, stackTrace);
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
        // The buttons have room around their words already.
        padding: EdgeInsets.symmetric(horizontal: sideMargin(context) - 12),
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
    final spacing = sideMargin(context);
    const cardRatio = 0.72;
    final itemCount = folders.length + notebooks.length;
    return CustomScrollView(
      // What a search found is under the keyboard otherwise.
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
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
                      maxCrossAxisExtent: 212,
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
                Widget lit(Widget card) => index == folders.length
                    ? GuideSpot(HomeSpot.notebook, child: card)
                    : card;
                return _draggable(
                  key: ValueKey(notebook.id),
                  canDrag: canDrag,
                  selected: selected,
                  onHeld: () => viewModel.pickNotebook(notebook.id),
                  pile: DragPile(viewModel: viewModel, notebook: notebook),
                  card: lit(
                    NotebookCard(
                      notebook: notebook,
                      pinned: library.isPinned(notebook.id),
                      onOpen: selecting
                          ? () => viewModel.toggleNotebook(notebook.id)
                          : () => _open(context, Routes.notebook(notebook.id)),
                      onSelect: () => viewModel.toggleNotebook(notebook.id),
                      canDrag: canDrag,
                      selecting: selecting,
                      selected: selected,
                      onShare: (origin) =>
                          _shareNotebook(context, notebook, origin),
                      onRename: () => _renameNotebook(context, notebook),
                      onMove: () => _moveNotebook(context, notebook),
                      onPin: () => tryOrTell(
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

/// Says, below what's found, how far reading the scanned pages has come. It
/// comes and goes without moving the list.
class _ScansBeingRead extends StatelessWidget {
  const _ScansBeingRead(this.progress);

  final ({int done, int total})? progress;

  @override
  Widget build(BuildContext context) {
    final progress = this.progress;
    if (progress == null || progress.total == 0) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(height: 1),
        Padding(
          padding:
              const EdgeInsets.fromLTRB(16, 8, 16, 12) +
              EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
          child: ScanReadingProgress(progress),
        ),
      ],
    );
  }
}

/// Opens the notebook at [path]. A search is still there after it, but not
/// its keyboard, which would cover what was found.
void _open(BuildContext context, String path) {
  closeKeyboard();
  context.go(path);
}

/// Pages whose words have what's searched for, under the notebooks found
/// by name.
List<Widget> _noteMatchSlivers(
  BuildContext context,
  NotebookListViewModel viewModel,
) {
  final theme = Theme.of(context);
  final matches = viewModel.noteMatches;
  final reading = viewModel.readingNotes;
  final scans = viewModel.readingScans;
  final side = sideMargin(context);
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
            scans == null
                ? 'No pages with that.'
                : scans.total == 0
                ? 'Looking…'
                : 'Nothing yet.',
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
          onTap: () => _open(
            context,
            Routes.notebookAt(
              match.notebookId,
              match.pageIndex,
              find: viewModel.search.trim(),
            ),
          ),
        );
      },
    ),
    if (viewModel.handwritingUnread && reading == null)
      SliverPadding(
        padding: EdgeInsets.fromLTRB(side, 8, side, 0),
        sliver: SliverToBoxAdapter(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  "Handwriting isn't searched yet.",
                  style: theme.textTheme.bodySmall,
                ),
              ),
              TextButton(
                onPressed: () => _searchHandwriting(context, viewModel),
                child: const Text('Search it'),
              ),
            ],
          ),
        ),
      ),
  ];
}

/// Asks for what it takes to search handwriting too, then does.
Future<void> _searchHandwriting(
  BuildContext context,
  NotebookListViewModel viewModel,
) async {
  final canRead = await showHandwritingSheet(
    context,
    why: 'To search what you wrote by hand,',
  );
  if (canRead == true) await viewModel.startSearching();
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  /// A button under them.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final covers = CoverColors.of(context);
    return Center(
      // The keyboard leaves little room on a phone on its side.
      child: SingleChildScrollView(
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
            if (action case final action?) ...[
              const SizedBox(height: 8),
              action,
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
  final notebook = await tryOrTell(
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
  final notebook = await tryOrTell(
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
  final action = await showSheet<_CreateAction>(
    context,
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
      await importPdf(context);
    case _CreateAction.scan:
      await _scanPages(context);
    case _CreateAction.notebookFile:
      await pickNotebookFile(context);
  }
}

/// Lets the user photograph pages, which then open as a new notebook.
Future<void> _scanPages(BuildContext context) async {
  final viewModel = context.read<NotebookListViewModel>();
  final router = GoRouter.of(context);
  await tryOrTell(context, viewModel.startScan, "Couldn't start.");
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
  await tryOrTell(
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
  await tryOrTell(
    context,
    () => viewModel.renameFolder(folder.id, name),
    "Couldn't rename the folder.",
  );
}

Future<void> _recolorFolder(BuildContext context, Folder folder) async {
  final viewModel = context.read<NotebookListViewModel>();
  final color = await pickFolderColor(context, current: folder.shownColor);
  if (color == null || !context.mounted) return;
  await tryOrTell(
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
  await tryOrTell(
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
  await tryOrTell(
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
  await tryOrTell(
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
  final were = await tryOrTell(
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
  final binned = await tryOrTell(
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

Future<void> _renameNotebook(BuildContext context, Notebook notebook) async {
  final viewModel = context.read<NotebookListViewModel>();
  final name = await showNotebookNameDialog(
    context,
    title: 'Rename notebook',
    confirmLabel: 'Save',
    initialName: notebook.title,
  );
  if (name == null || !context.mounted) return;
  await tryOrTell(
    context,
    () => viewModel.renameNotebook(notebook.id, name),
    "Couldn't rename the notebook.",
  );
}

/// Asks what to share [notebook] as, then offers it to other apps.
Future<void> _shareNotebook(
  BuildContext context,
  Notebook notebook,
  Rect origin,
) async {
  final viewModel = context.read<NotebookListViewModel>();
  final asPdf = await showSheet<bool>(context, builder: _shareChoices);
  if (asPdf == null || !context.mounted) return;
  final path = await tryOrTell(
    context,
    () => asPdf
        ? viewModel.exportPdf(notebook)
        : viewModel.exportNotebook(notebook.id),
    asPdf ? "Couldn't make the PDF." : "Couldn't make the notebook file.",
  );
  if (path == null || !context.mounted) return;
  await tryOrTell(
    context,
    () => SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            path,
            mimeType: asPdf ? 'application/pdf' : NotebookFile.mimeType,
          ),
        ],
        subject: notebook.title,
        sharePositionOrigin: origin,
      ),
    ),
    "Couldn't share the notebook.",
  );
}

/// What a notebook can be shared as: true for a PDF, false for a file only
/// this app opens.
Widget _shareChoices(BuildContext context) => SafeArea(
  child: SingleChildScrollView(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetTitle('Share this notebook'),
        ListTile(
          leading: const Icon(LucideIcons.fileText),
          title: const Text('As a PDF'),
          subtitle: const Text('Anyone can open it or print it.'),
          onTap: () => Navigator.pop(context, true),
        ),
        ListTile(
          leading: const Icon(LucideIcons.notebookPen),
          title: const Text('As a notebook'),
          subtitle: const Text(
            'To go on writing in it. They need LockIn Z to open it.',
          ),
          onTap: () => Navigator.pop(context, false),
        ),
      ],
    ),
  ),
);

Future<void> _deleteNotebook(BuildContext context, Notebook notebook) async {
  final viewModel = context.read<NotebookListViewModel>();
  final messenger = ScaffoldMessenger.of(context);
  final moved = await tryOrTell(context, () async {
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

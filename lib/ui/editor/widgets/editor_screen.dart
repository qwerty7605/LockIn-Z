import 'dart:async';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart' show openFiles;
import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../data/repositories/image_repository.dart'
    show WebImageException;
import '../../../data/repositories/notebook_text_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/services/phone_voice.dart';
import '../../../domain/models/image_drop.dart';
import '../../../domain/models/plan_item.dart';
import '../../../domain/models/recording.dart';
import '../../../domain/models/side_by_side.dart';
import '../../../domain/models/tool_bar_preferences.dart';
import '../../../domain/models/tool_preferences.dart';
import '../../../routing/routes.dart';
import '../../alarms/widgets/alarm_switch.dart';
import '../../calculator/view_models/calculator_view_model.dart';
import '../../core/ask.dart';
import '../../core/clock_text.dart';
import '../../core/floating_pill.dart';
import '../../core/floating_window.dart';
import '../../core/layout/window_size.dart';
import '../../core/measured.dart';
import '../../core/menu_label.dart';
import '../../core/picture_files.dart';
import '../../core/sheet.dart';
import '../../core/try_or_tell.dart';
import '../../planner/widgets/plan_item_sheet.dart';
import '../../reading/view_models/pages_reading.dart';
import '../../reading/view_models/reading_view_model.dart';
import '../../reading/widgets/reading_bar.dart';
import '../../browser/view_models/browser_view_model.dart';
import '../../browser/widgets/browser_screen.dart';
import '../../browser/widgets/browser_view.dart';
import '../../stickers/widgets/sticker_sheet.dart';
import '../../straighten/widgets/straighten_screen.dart';
import '../../timer/widgets/study_timer.dart';
import '../../../data/repositories/search_repository.dart';
import '../ink/ink_pointer.dart';
import '../view_models/editor_view_model.dart';
import '../view_models/find_view_model.dart';
import '../view_models/page_ink.dart';
import '../view_models/ruler_view_model.dart';
import '../view_models/zoom_box_view_model.dart';
import 'auto_text_sheet.dart';
import 'day_pages_sheet.dart';
import 'own_tabs_sheet.dart';
import 'bookmarks_sheet.dart';
import 'drawing_settings_sheet.dart';
import 'floating_tool_bar.dart';
import 'options_card.dart';
import 'name_above_bar.dart';
import 'page_canvas.dart';
import 'paste_bar.dart';
import 'pen_watch.dart';
import 'find_bar.dart';
import 'page_designs_sheet.dart';
import 'link_picker.dart';
import 'page_overview.dart';
import 'planner_tabs.dart';
import 'page_scroller.dart';
import 'paper_sheet.dart';
import 'player_bar.dart';
import 'ruler.dart';
import 'recordings_sheet.dart';
import 'selection_bar.dart';
import 'shown_page.dart';
import 'side_by_side.dart';
import 'table_editor.dart';
import 'note_editor.dart';
import 'replace_dialog.dart';
import 'text_editor_dialog.dart';
import '../../../domain/models/page_link.dart';
import '../../../domain/models/page_text.dart';
import 'text_choices.dart';
import 'tool_bar.dart';
import 'tool_bar_sheet.dart';
import 'zoom_box.dart';
import 'zoom_frame.dart';

/// Where the user writes: the open notebook's pages in a column on a desk
/// background, which scrolls and zooms. Phones give the pages nearly the
/// whole width and tablets leave a wider margin. The tools are where the
/// user put them: along a side, or floating over the pages. Until then
/// phones have them at the bottom, where thumbs reach, and tablets at the
/// top. Web search opens beside the pages on tablets, and over them on
/// phones, or floats on them in a small window. The zoom box is along the
/// bottom. A [SideBySide] above it says whether it shares the screen with
/// another notebook.
class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, this.initialPage, this.find = ''});

  /// The page to show first, from 0, such as one a search found.
  final int? initialPage;

  /// The words to look for as it opens, from [initialPage] on.
  final String find;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final StreamSubscription<void> _penFirstUsed;
  late final StreamSubscription<ImageDrop> _imagesDropped;
  late final StreamSubscription<NoSoundReason> _soundLost;
  late final StreamSubscription<void> _languageMissing;
  late final StreamSubscription<({PageInk page, Offset at, PageText? text})>
  _textWanted;
  final _scroller = GlobalKey<PageScrollerState>();
  final _focus = FocusNode(debugLabel: 'editor');

  /// Whether web search is open beside the pages, on tablets, or in a window
  /// over them, and how much of the room it takes beside them.
  bool _browserOpen = false;
  double _browserShare = 0.42;

  /// Web search over the pages, on phones, while it's open.
  Route<void>? _browserRoute;

  /// Whether the last touch was on web search beside or over the pages, so
  /// Back goes back there. The touch reaches web search before the screen.
  bool _browserTouched = false;
  bool _touchInBrowser = false;

  /// Finds words on the pages, while the find bar is open.
  FindViewModel? _finder;
  StreamSubscription<MatchToShow>? _finderMatches;

  /// How much of the pages the find bar covers.
  double _findBarHeight = 0;

  /// The zoom box, while it's open, and the page it was last on.
  ZoomBoxViewModel? _zoomBox;

  /// What reads the pages aloud, while something does.
  ReadingViewModel? _reading;

  /// The ruler, while it's on the pages.
  RulerViewModel? _ruler;
  StreamSubscription<void>? _zoomBoxMoves;
  String? _zoomBoxPage;

  /// Where pens are, on the pages and in the zoom box, and on a notebook
  /// beside this one.
  late final PenWatch _pens =
      context.getInheritedWidgetOfExactType<SideBySide>()?.pens ?? PenWatch();

  /// Stops a finger that draws when a pen lands.
  late final VoidCallback _cancelFinger;

  /// The calculator over the app, which puts what it works out on the page of
  /// the notebook touched last.
  late final _calculator = context.read<CalculatorViewModel?>();

  /// How this notebook shares the screen with another one, if it does.
  SharedScreen? _shared;

  /// Whether web search covers the pages, unless it floats: only tablets have
  /// room for it beside them, and not when another notebook is there.
  bool get _browserCovers =>
      _shared != null || WindowSize.of(context) == WindowSize.compact;

  /// Whether [EditorScreen.initialPage] still needs showing.
  late bool _initialPageWaiting = widget.initialPage != null;

  @override
  void initState() {
    super.initState();
    final viewModel = context.read<EditorViewModel>();
    _calculator?.pageTouched(this, _addCalculation);
    _cancelFinger = viewModel.cancelFinger;
    _pens.addListener(_cancelFinger);
    _penFirstUsed = viewModel.onPenFirstUsed.listen((_) => _explainPenMode());
    _imagesDropped = viewModel.onImagesDropped.listen(
      (drop) => _addDroppedImages(viewModel, drop),
    );
    unawaited(
      viewModel.takeSharedPictures((files) => _addImages(viewModel, files)),
    );
    _soundLost = viewModel.onSoundLost.listen(_explainNoSound);
    _textWanted = viewModel.onTextWanted.listen(
      (wanted) => _typeText(viewModel, wanted),
    );
    _languageMissing = viewModel.onLanguageMissing.listen(
      (_) => _offerLanguage(viewModel),
    );
    _lifecycle = AppLifecycleListener(
      onPause: viewModel.appPaused,
      onResume: viewModel.appResumed,
    );
    _plannerPages = viewModel.pagesToShow.listen(
      (jump) => _scroller.currentState?.showPage(
        jump.index,
        inPlaceOf: jump.inPlaceOf,
        // A page just added is laid out in the next frame.
        pageCount: viewModel.pages.length,
      ),
    );
    _webLinks = viewModel.webLinks.listen(_offerWebLink);
    _linksToFollow = viewModel.linksToFollow.listen(
      (link) => _followLink(viewModel, link),
    );
    _notesToOpen = viewModel.notesToOpen.listen(
      (note) => unawaited(_openNote(viewModel, note.page, note.text)),
    );
    _planEntries = viewModel.entriesToAdd.listen(
      (add) => unawaited(_addPlanEntry(viewModel, add)),
    );
    unawaited(
      viewModel.ready.then((_) {
        if (viewModel.leavesOutPdf) unawaited(_offerLeftOutPdf(viewModel));
        unawaited(_continueScan(viewModel));
        return _addLostPhoto(viewModel);
      }),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shared = SideBySide.maybeOf(context)?.shared;
    // Keys work on this one at once, if the other one had them.
    if (_shared != null && shared == null) _focus.requestFocus();
    _shared = shared;
  }

  /// Says why the pages of a PDF are blank, and asks whether to show it.
  Future<void> _offerLeftOutPdf(EditorViewModel viewModel) async {
    if (!mounted) return;
    final show = await ask(
      context,
      title: 'Show the PDF?',
      text:
          'LockIn Z closed by itself while it was reading the PDF in this '
          'notebook, so the PDF is left out for now. If it closes again when '
          'you show it, something is wrong with the PDF.\n\n'
          'Your writing is safe either way.',
      yes: 'Show it',
      no: 'Not now',
    );
    if (show && mounted) await viewModel.showLeftOutPdfs();
  }

  /// Web addresses that PDF links tapped go to.
  late final StreamSubscription<Uri> _webLinks;
  late final StreamSubscription<PageLink> _linksToFollow;

  /// Sticky notes the user tapped.
  late final StreamSubscription<({PageInk page, PageText text})> _notesToOpen;

  /// Planner entries a planner page asked to add.
  late final StreamSubscription<PlanAdd> _planEntries;

  /// Asks what the planner's day pages should have, and gives them that.
  Future<void> _editDayPages(EditorViewModel viewModel) async {
    final now = viewModel.plannerDayPage;
    if (now == null) return;
    final choice = await showDayPagesSheet(
      context,
      sample: now.template,
      pageSize: now.size,
    );
    if (choice == null) return;
    viewModel.setPlannerDayPages(choice.day, clock24: choice.clock24);
  }

  /// Whether the entry form is open, so a second tap doesn't open another.
  bool _addingPlanEntry = false;

  /// Opens the entry form for [add], and adds what the user made to the
  /// planner.
  Future<void> _addPlanEntry(EditorViewModel viewModel, PlanAdd add) async {
    if (_addingPlanEntry) return;
    _addingPlanEntry = true;
    try {
      await _openPlanEntry(viewModel, add);
    } finally {
      _addingPlanEntry = false;
    }
  }

  Future<void> _openPlanEntry(EditorViewModel viewModel, PlanAdd add) async {
    final messenger = ScaffoldMessenger.of(context);
    final kinds = await viewModel.planKindChoices();
    final notebooks = await viewModel.notebooksToLink();
    final ring = await viewModel.newRemindersRing();
    if (!mounted) return;
    PlanKind? kindWithId(String id) =>
        kinds.where((kind) => kind.id == id).firstOrNull;
    final hour = add.hour;
    final edit = await showPlanItemSheet(
      context,
      day: add.day,
      start: hour == null ? null : hour * 60,
      // To-dos go in the page's list, and what's planned at an hour at that
      // hour, which an event does.
      kind: add.todo
          ? kindWithId(PlanKind.todo.id) ??
                kinds.where((kind) => kind.canBeDone).firstOrNull
          : kindWithId(PlanKind.event.id) ??
                kinds.where((kind) => !kind.canBeDone).firstOrNull,
      allDay: add.todo,
      remindBefore: hour == null ? null : const Duration(minutes: 10),
      ring: ring,
      notebooks: notebooks,
      kinds: kinds,
      subjects: viewModel.planSubjects,
    );
    if (edit is! SavePlan) return;
    try {
      await viewModel.addPlanEntry(edit.item);
      messenger.showSnackBar(
        const SnackBar(content: Text('Added to your calendar.')),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't add it to your calendar.")),
      );
      return;
    }
    if (edit.item.rings && mounted) await askToRing(context);
  }

  /// Puts a table the user fills in on the page in view.
  Future<void> _addTable(EditorViewModel viewModel) async {
    final made = await showTableEditor(context);
    if (made == null || !mounted) return;
    final point = _scroller.currentState?.middleOfPage(viewModel.currentPage);
    if (point == null || point.index >= viewModel.pages.length) return;
    final page = viewModel.pages[point.index];
    viewModel.addTable(
      page,
      point.offset * (page.width / point.pageSize.width),
      made.cells,
      made.table,
    );
  }

  /// Replaces typed words in all of the notebook, starting from [find].
  Future<void> _replace(EditorViewModel viewModel, String find) async {
    final messenger = ScaffoldMessenger.of(context);
    final wanted = await askReplacing(context, find: find);
    if (wanted == null || !mounted) return;
    final (:places, :pages) = await viewModel.replaceTyped(
      wanted.find,
      wanted.to,
      matchCase: wanted.matchCase,
      wholeWords: wanted.wholeWords,
    );
    if (!mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          content: Text(
            places == 0
                ? 'Nothing typed in this notebook says that.'
                : 'Replaced in $places ${places == 1 ? 'place' : 'places'} '
                      'on $pages ${pages == 1 ? 'page' : 'pages'}.',
          ),
          action: places == 0
              ? null
              : SnackBarAction(label: 'Undo', onPressed: viewModel.undo),
        ),
      );
  }

  /// Makes the contents page, or makes it anew, and shows it.
  Future<void> _makeContents(EditorViewModel viewModel) async {
    final messenger = ScaffoldMessenger.of(context);
    final index = await viewModel.makeContents();
    if (!mounted) return;
    if (index != null) {
      _scroller.currentState?.showPage(index);
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Nothing to list yet. Bookmark some pages, or type titles and '
            'headings on them.',
          ),
        ),
      );
  }

  /// Puts a sticky note on the page in view.
  Future<void> _addNote(EditorViewModel viewModel) async {
    final said = await showNoteEditor(context);
    if (said == null || !mounted) return;
    final point = _scroller.currentState?.middleOfPage(viewModel.currentPage);
    if (point == null || point.index >= viewModel.pages.length) return;
    final page = viewModel.pages[point.index];
    viewModel.addNote(
      page,
      point.offset * (page.width / point.pageSize.width),
      said,
    );
  }

  Future<void> _openNote(
    EditorViewModel viewModel,
    PageInk page,
    PageText note,
  ) async {
    if (!mounted || !(ModalRoute.isCurrentOf(context) ?? true)) return;
    final said = await showNoteEditor(context, text: note.content);
    if (said != null) viewModel.editNote(page, note.id, said);
  }

  void _openCalculator() => unawaited(_calculator?.open());

  /// Puts what the calculator worked out on the page in view, and says so if
  /// another screen covers it.
  void _addCalculation(String text) {
    if (!mounted) return;
    _addText(
      text,
      cut: false,
      tell: !(ModalRoute.of(context)?.isCurrent ?? true),
    );
  }

  /// Puts a link the user picks on the page in view, as text.
  Future<void> _addLink(EditorViewModel viewModel) async {
    final picked = await pickLink(context, viewModel);
    if (picked == null || !mounted) return;
    _addText(picked.name, cut: false, link: picked.link);
  }

  /// Goes to the page [link] leads to, here or in another notebook, with a
  /// way back.
  Future<void> _followLink(EditorViewModel viewModel, PageLink link) async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    void offerWayBack(String from, VoidCallback back) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('You came from $from.'),
          persist: false,
          duration: const Duration(seconds: 6),
          action: SnackBarAction(label: 'Go back', onPressed: back),
        ),
      );
    final from = viewModel.currentPage;
    if (viewModel.indexOfLink(link) case final index?) {
      _scroller.currentState?.showPage(index);
      if (index != from) {
        offerWayBack('page ${from + 1}', () {
          if (mounted) _scroller.currentState?.showPage(from);
        });
      }
      return;
    }
    final found = await tryOrTell(
      context,
      () async => (place: await viewModel.placeOfLink(link)),
      "Couldn't open the link.",
    );
    if (found == null || !mounted) return;
    final place = found.place;
    if (place == null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text("What this link led to isn't here any more."),
          ),
        );
      return;
    }
    final here = router.state.uri;
    final wasAlone = Routes.notebooksAt(here).length < 2;
    final back = wasAlone
        ? Routes.notebookAt(viewModel.notebookId, from)
        : '$here';
    router.go(Routes.notebookAt(place.notebookId, place.index));
    offerWayBack('“${viewModel.notebook?.title ?? ''}”', () {
      router.go(back);
    });
  }

  /// Says where a PDF's link to a website goes, and offers to open it in
  /// web search or copy it, rather than leaving the notes unasked.
  Future<void> _offerWebLink(Uri url) async {
    final web = url.isScheme('http') || url.isScheme('https');
    final open = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Link to a website'),
        content: SelectableText(url.toString()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              unawaited(Clipboard.setData(ClipboardData(text: '$url')));
              Navigator.pop(context, false);
            },
            child: const Text('Copy link'),
          ),
          if (web)
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Open'),
            ),
        ],
      ),
    );
    if (open != true || !mounted) return;
    unawaited(context.read<BrowserViewModel>().submit('$url'));
    if (_browserCovers || !_browserOpen) _toggleBrowser();
  }

  /// Pages a planner's links and tabs go to.
  late final StreamSubscription<PageJump> _plannerPages;

  late final AppLifecycleListener _lifecycle;

  @override
  void dispose() {
    _calculator?.pageClosed(this);
    _pens.removeListener(_cancelFinger);
    unawaited(_finderMatches?.cancel());
    unawaited(_plannerPages.cancel());
    unawaited(_webLinks.cancel());
    unawaited(_linksToFollow.cancel());
    unawaited(_notesToOpen.cancel());
    unawaited(_planEntries.cancel());
    _finder?.dispose();
    unawaited(_zoomBoxMoves?.cancel());
    _zoomBox?.dispose();
    _ruler?.dispose();
    _reading?.dispose();
    _lifecycle.dispose();
    _penFirstUsed.cancel();
    _imagesDropped.cancel();
    _soundLost.cancel();
    _languageMissing.cancel();
    _textWanted.cancel();
    _focus.dispose();
    _touchHintTimer?.cancel();
    super.dispose();
  }

  void _openVersions(EditorViewModel viewModel) {
    // Saved before, so bringing back a version can't be followed by undo
    // steps for the notebook as it was.
    viewModel.saveNow();
    unawaited(context.push(Routes.versionsPath(viewModel.notebookId)));
  }

  /// Lets the user type text where the text tool tapped, or change the
  /// text it tapped.
  Future<void> _typeText(
    EditorViewModel viewModel,
    ({PageInk page, Offset at, PageText? text}) wanted,
  ) async {
    if (wanted.text?.table != null) {
      return editSelectedTable(context, viewModel);
    }
    final typed = await showPageTextEditor(
      context,
      viewModel,
      text: wanted.text,
    );
    if (typed == null || !mounted) return;
    final text = wanted.text;
    if (text == null) {
      viewModel.addTypedText(
        wanted.page,
        wanted.at,
        typed.content,
        look: typed.look,
      );
    } else if (viewModel.selectedText?.id == text.id) {
      typed.content.trim().isEmpty
          ? viewModel.deleteSelection()
          : viewModel.editText(typed.content, look: typed.look);
    }
  }

  /// Writing should become text, but its language isn't on this device, such
  /// as after settings came back from a backup.
  void _offerLanguage(EditorViewModel viewModel) {
    final language = handwritingLanguage(viewModel).name;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('To turn writing into text, download $language first.'),
        action: SnackBarAction(
          label: 'Open',
          onPressed: () => showAutoTextSheet(context, viewModel),
        ),
      ),
    );
  }

  /// The ⋮ menu's items for two notebooks at once.
  List<PopupMenuEntry<_MenuItem>> _sideItems(SharedScreen? shared) => [
    if (SideBySide.maybeOf(context)?.onOpenAnother != null)
      const PopupMenuItem(
        value: _MenuItem.openAnother,
        child: MenuLabel(LucideIcons.columns2, 'Open another notebook'),
      ),
    if (shared != null) ...[
      if (shared.onShowOther != null)
        const PopupMenuItem(
          value: _MenuItem.showOther,
          child: MenuLabel(LucideIcons.squareStack, 'Show the other notebook'),
        )
      else
        PopupMenuItem(
          value: _MenuItem.swapSides,
          child: MenuLabel(
            shared.isStacked
                ? LucideIcons.arrowUpDown
                : LucideIcons.arrowLeftRight,
            'Swap places',
          ),
        ),
      if (shared.onTurn != null)
        PopupMenuItem(
          value: _MenuItem.turnSides,
          child: shared.isStacked
              ? const MenuLabel(LucideIcons.columns2, 'Put side by side')
              : const MenuLabel(LucideIcons.rows2, 'Put one above the other'),
        ),
      const PopupMenuItem(
        value: _MenuItem.closeSide,
        child: MenuLabel(LucideIcons.x, 'Close this notebook'),
      ),
    ],
  ];

  void _showBookmarks(EditorViewModel viewModel) => showBookmarksSheet(
    context,
    viewModel,
    onMakeContents: () => unawaited(_makeContents(viewModel)),
    goTo: (index) => _scroller.currentState?.showPage(index),
  );

  /// Does what the ⋮ menu's [item] does.
  void _onMenuItem(
    _MenuItem item,
    EditorViewModel viewModel,
    ToolBarPlace place, {
    required bool isPhone,
  }) => switch (item) {
    _MenuItem.study => unawaited(
      context.push(Routes.studyPath(viewModel.notebookId)),
    ),
    _MenuItem.openAnother => SideBySide.maybeOf(context)?.onOpenAnother?.call(),
    _MenuItem.showOther => _shared?.onShowOther?.call(),
    _MenuItem.swapSides => _shared?.onSwap(),
    _MenuItem.turnSides => _shared?.onTurn?.call(),
    _MenuItem.closeSide => _shared?.onClose(),
    _MenuItem.studyTimer => showStudyTimer(context),
    _MenuItem.webSearch => _toggleBrowser(),
    _MenuItem.bookmarks => _showBookmarks(viewModel),
    _MenuItem.versions => _openVersions(viewModel),
    _MenuItem.pages => _openPageOverview(),
    _MenuItem.twoPages => viewModel.setTwoPages(!viewModel.twoPages),
    _MenuItem.find => _openFind(),
    _MenuItem.zoomBox => _toggleZoomBox(viewModel),
    _MenuItem.readAloud => _toggleReading(viewModel),
    _MenuItem.calculator => _openCalculator(),
    _MenuItem.ruler => _toggleRuler(),
    _MenuItem.laser => viewModel.switchTool(EditorTool.laser),
    _MenuItem.drawWithFinger => viewModel.setDrawWithFinger(
      !viewModel.drawWithFinger,
    ),
    _MenuItem.addPage => _addPage(viewModel),
    _MenuItem.pageDesigns => _openPageDesigns(viewModel),
    _MenuItem.deletePage => _deletePage(viewModel),
    _MenuItem.paper => showPaperSheet(context, viewModel),
    _MenuItem.dayPages => _editDayPages(viewModel),
    _MenuItem.ownTabs => showOwnTabsSheet(context, viewModel),
    _MenuItem.autoText => showAutoTextSheet(context, viewModel),
    _MenuItem.drawingSettings => showDrawingSettings(context, viewModel),
    _MenuItem.toolBar => showToolBarSheet(
      context,
      viewModel,
      place: place,
      wideBar: !isPhone,
    ),
    _MenuItem.takePhoto => _takePhoto(viewModel),
    _MenuItem.scanPages => _scanPages(viewModel),
    _MenuItem.insertImage => _insertImages(viewModel),
    _MenuItem.paste => _paste(viewModel),
    _MenuItem.stickers => _addSticker(viewModel),
    _MenuItem.table => unawaited(_addTable(viewModel)),
    _MenuItem.contents => unawaited(_makeContents(viewModel)),
    _MenuItem.note => unawaited(_addNote(viewModel)),
    _MenuItem.link => unawaited(_addLink(viewModel)),
    _MenuItem.recordings => _showRecordings(viewModel),
    _MenuItem.exportPdf => _exportPdf(viewModel),
    _MenuItem.sharePageImage => _sharePageImage(viewModel),
    _MenuItem.feedback => unawaited(context.push(Routes.reportPath)),
  };

  /// Does what the tool bar's [shortcut] does: undoes, redoes, or what
  /// the same thing in the ⋮ menu does.
  void _runShortcut(ToolBarShortcut shortcut, EditorViewModel viewModel) =>
      switch (shortcut) {
        ToolBarShortcut.undo => viewModel.undo(),
        ToolBarShortcut.redo => viewModel.redo(),
        ToolBarShortcut.takePhoto => _takePhoto(viewModel),
        ToolBarShortcut.insertImage => _insertImages(viewModel),
        ToolBarShortcut.pasteImage => _paste(viewModel),
        ToolBarShortcut.stickers => _addSticker(viewModel),
        ToolBarShortcut.addPage => _addPage(viewModel),
        ToolBarShortcut.pages => _openPageOverview(),
        ToolBarShortcut.paper => showPaperSheet(context, viewModel),
        ToolBarShortcut.find => _openFind(),
        ToolBarShortcut.recordings => _showRecordings(viewModel),
        ToolBarShortcut.studyTimer => showStudyTimer(context),
        ToolBarShortcut.exportPdf => _exportPdf(viewModel),
        ToolBarShortcut.sharePage => _sharePageImage(viewModel),
        ToolBarShortcut.scanPages => _scanPages(viewModel),
        ToolBarShortcut.zoomBox => _toggleZoomBox(viewModel),
        ToolBarShortcut.readAloud => _toggleReading(viewModel),
        ToolBarShortcut.calculator => _openCalculator(),
        ToolBarShortcut.ruler => _toggleRuler(),
        ToolBarShortcut.openAnother => SideBySide.maybeOf(
          context,
        )?.onOpenAnother?.call(),
      };

  /// Takes a photo with the camera, and puts it on the page in view.
  Future<void> _takePhoto(EditorViewModel viewModel) async {
    final messenger = ScaffoldMessenger.of(context);
    final String? path;
    try {
      path = await viewModel.takePhoto();
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't open the camera.")),
      );
      return;
    }
    if (path != null) await _addPhoto(viewModel, path);
  }

  /// Goes on with a photo that was taken when Android closed the app.
  Future<void> _addLostPhoto(EditorViewModel viewModel) async {
    try {
      final path = await viewModel.lostPhoto();
      if (path != null) await _addPhoto(viewModel, path);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
    }
  }

  /// Lets the user straighten the photo at [path], and puts it in the middle
  /// of the page in view, selected. The app's copy of it is deleted.
  Future<void> _addPhoto(EditorViewModel viewModel, String path) async {
    try {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final pixelRatio = MediaQuery.devicePixelRatioOf(context);
      final straight = await showStraightenScreen(
        context,
        loadPhoto: () => viewModel.loadPhoto(path),
      );
      if (straight == null || !mounted) return;
      final point = _scroller.currentState?.middleOfPage(viewModel.currentPage);
      if (point == null || point.index >= viewModel.pages.length) return;
      final page = viewModel.pages[point.index];
      final scale = page.width / point.pageSize.width;
      try {
        await viewModel.addPhoto(
          page,
          straight,
          center: point.offset * scale,
          pointsPerPixel: scale / pixelRatio,
        );
      } catch (error, stackTrace) {
        _reportError(error, stackTrace);
        messenger.showSnackBar(
          const SnackBar(content: Text("Couldn't add the photo.")),
        );
      }
    } finally {
      await viewModel.forgetPhoto(path);
    }
  }

  /// Whether pages photographed before are being added.
  bool _addsPages = false;

  /// Lets the user photograph pages in one go, and adds them after the page
  /// in view.
  Future<void> _scanPages(EditorViewModel viewModel) async {
    if (_addsPages) return;
    try {
      await viewModel.startScan();
      if (mounted) await _openScan(viewModel);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
    }
  }

  Future<void> _openScan(EditorViewModel viewModel) async {
    final isDone = await context.push<bool>(Routes.scanPath);
    if (isDone == true && mounted) await _addScannedPages(viewModel);
  }

  /// Goes on with pages photographed for this notebook that aren't in it yet:
  /// a new one made for them, or if the app was closed meanwhile.
  Future<void> _continueScan(EditorViewModel viewModel) async {
    try {
      final scan = await viewModel.scanUnderWay();
      if (scan == null || !mounted) return;
      await (scan.isFinished
          ? _addScannedPages(viewModel)
          : _openScan(viewModel));
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
    }
  }

  Future<void> _addScannedPages(EditorViewModel viewModel) async {
    if (_addsPages) return;
    _addsPages = true;
    final messenger = ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(
          content: Text('Adding the pages…'),
          duration: Duration(minutes: 1),
        ),
      );
    try {
      final added = await viewModel.addScannedPages();
      messenger.clearSnackBars();
      if (added == null || !mounted) return;
      final (:first, :count) = added;
      // Scroll once the new pages are laid out.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _scroller.currentState?.showPage(first),
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(count == 1 ? 'Added 1 page.' : 'Added $count pages.'),
        ),
      );
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: const Text(
              "Couldn't add all the pages. The others aren't lost.",
            ),
            action: SnackBarAction(
              label: 'Try again',
              onPressed: () {
                if (mounted) unawaited(_addScannedPages(viewModel));
              },
            ),
          ),
        );
    } finally {
      _addsPages = false;
    }
  }

  /// Lets the user pick images, and puts them in the middle of the page in
  /// view.
  Future<void> _insertImages(EditorViewModel viewModel) async {
    final messenger = ScaffoldMessenger.of(context);
    final List<XFile> files;
    try {
      files = await openFiles(acceptedTypeGroups: const [pictureFiles]);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't open the file picker.")),
      );
      return;
    }
    if (files.isEmpty || !mounted) return;
    await _addImages(viewModel, [
      for (final file in files) (path: file.path, name: file.name),
    ]);
  }

  /// Pastes what was copied last: from a page, or a picture or text in
  /// another app.
  Future<void> _paste(EditorViewModel viewModel) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (await viewModel.pastesCopy()) {
        if (mounted) await _pasteCopy(viewModel);
        return;
      }
      final picture = await viewModel.clipboardImage();
      if (!mounted) return;
      if (picture != null) {
        await _addImages(viewModel, [picture]);
        return;
      }
      final (:text, :cut) = await viewModel.clipboardText();
      if (!mounted) return;
      if (text.isNotEmpty) {
        _addText(text, cut: cut);
        return;
      }
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Nothing to paste. Copy text or a picture first.'),
        ),
      );
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't paste.")));
    }
  }

  /// Puts what was copied from a page in the middle of the page in view,
  /// selected.
  Future<void> _pasteCopy(EditorViewModel viewModel) async {
    final messenger = ScaffoldMessenger.of(context);
    final point = _scroller.currentState?.middleOfPage(viewModel.currentPage);
    if (point == null || point.index >= viewModel.pages.length) return;
    final page = viewModel.pages[point.index];
    try {
      await viewModel.paste(
        page,
        center: point.offset * (page.width / point.pageSize.width),
      );
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't paste.")));
    }
  }

  /// Opens the sticker collection, and puts the sticker picked in the
  /// middle of the page in view, selected.
  Future<void> _addSticker(EditorViewModel viewModel) async {
    final sticker = await showStickerSheet(context);
    if (sticker == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final point = _scroller.currentState?.middleOfPage(viewModel.currentPage);
    if (point == null || point.index >= viewModel.pages.length) return;
    final page = viewModel.pages[point.index];
    // Page points to a logical pixel.
    final scale = page.width / point.pageSize.width;
    final int failed;
    try {
      failed = await viewModel.addSticker(
        page,
        sticker,
        center: point.offset * scale,
      );
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't add the sticker.")),
      );
      return;
    }
    if (failed == 0) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          failed == sticker.images.length && sticker.ink.isEmpty
              ? "Couldn't add the sticker. Its pictures can't be read."
              : "Some of the sticker's pictures can't be read, so they're "
                    'left out.',
        ),
      ),
    );
  }

  /// Puts images dropped from another app where they were dropped, or in
  /// the middle of the page in view when that's off the pages.
  Future<void> _addDroppedImages(
    EditorViewModel viewModel,
    ImageDrop drop,
  ) async {
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final place = Offset(drop.x, drop.y) / pixelRatio;
    if (!_isMine(place)) return;
    final at = _scroller.currentState?.pointAt(place);
    await _addImages(viewModel, drop.files, at: at, unread: drop.failed);
  }

  /// Whether what's dropped at [place] on the screen is for this notebook,
  /// not the one beside it. The line between them counts as the second's.
  bool _isMine(Offset place) {
    final shared = _shared;
    if (shared == null || shared.onShowOther != null) {
      return !(shared?.isHidden ?? false);
    }
    final box = context.findRenderObject()! as RenderBox;
    final area = box.localToGlobal(Offset.zero) & box.size;
    return shared.side == NotebookSide.first
        ? area.contains(place)
        : area.inflate(SideBySidePlaces.line).contains(place);
  }

  /// Puts the images in [files] on a page, centered on [at] or else in the
  /// middle of the page in view, and selected. Says if some can't be added,
  /// counting [unread] that couldn't be read already. Returns the page's
  /// index if any were added.
  Future<int?> _addImages(
    EditorViewModel viewModel,
    List<({String path, String name})> files, {
    PagePoint? at,
    int unread = 0,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final point =
        at ?? _scroller.currentState?.middleOfPage(viewModel.currentPage);
    if (point == null || point.index >= viewModel.pages.length) return null;
    final page = viewModel.pages[point.index];
    // Page points to a logical pixel.
    final scale = page.width / point.pageSize.width;
    var failed = unread;
    if (files.isNotEmpty) {
      try {
        failed += await viewModel.addImages(
          page,
          files,
          center: point.offset * scale,
          pointsPerPixel: scale / pixelRatio,
        );
      } catch (error, stackTrace) {
        _reportError(error, stackTrace);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              files.length == 1
                  ? "Couldn't add the image."
                  : "Couldn't add the images.",
            ),
          ),
        );
        return null;
      }
    }
    if (failed == 0) return point.index;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          failed == 1
              ? "Couldn't add an image. It may be too big, or not a picture."
              : "Couldn't add $failed images. They may be too big, or not "
                    'pictures.',
        ),
      ),
    );
    return failed < files.length + unread ? point.index : null;
  }

  /// Opens web search: beside the pages on tablets, and over them on phones,
  /// or in a small window if the user has it float. Where it leaves the pages
  /// in view, the button also closes it.
  void _toggleBrowser() {
    final browser = context.read<BrowserViewModel>();
    if (browser.floats || !_browserCovers) {
      setState(() => _browserOpen = !_browserOpen);
      return;
    }
    // Shown in one place at a time.
    setState(() => _browserOpen = false);
    final route = _browserRoute = MaterialPageRoute<void>(
      builder: (_) => ChangeNotifierProvider.value(
        value: browser,
        child: BrowserScreen(
          onPicture: (picture) => _addWebPicture(picture, tell: true),
          onText: (text, {required cut}) =>
              _addText(text, cut: cut, tell: true),
          onFloat: () => _floatBrowser(true),
        ),
      ),
    );
    Navigator.of(context).push(route).whenComplete(() {
      if (_browserRoute == route) _browserRoute = null;
    });
  }

  /// Has web search float over the pages, or open as it does otherwise.
  void _floatBrowser(bool floats) {
    if (!mounted) return;
    context.read<BrowserViewModel>().setFloats(floats);
    // Shown in one place at a time.
    setState(() => _browserOpen = floats || !_browserCovers);
    if (!_browserOpen) _toggleBrowser();
  }

  /// Puts [picture] from web search in the middle of the page in view. With
  /// [tell], as on phones where web search covers the pages, says where.
  Future<void> _addWebPicture(WebPicture picture, {required bool tell}) async {
    final index = await _addImages(context.read<EditorViewModel>(), [picture]);
    if (tell && index != null && mounted) {
      _tellAdded('Picture added to page ${index + 1}.');
    }
  }

  /// Puts [picture], dragged out of web search beside the pages, where it
  /// was dropped, at [at] on the screen, once it's downloaded.
  Future<void> _dropWebPicture(Future<WebPicture> picture, Offset at) async {
    final viewModel = context.read<EditorViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    final point = _scroller.currentState?.pointAt(at);
    if (point == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Drop the picture on a page to add it.')),
      );
      return;
    }
    final WebPicture downloaded;
    try {
      downloaded = await picture;
    } on WebImageException {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            "Couldn't download the picture. The website may not allow it, "
            'or you may be offline.',
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    await _addImages(viewModel, [downloaded], at: point);
  }

  /// Puts [text] from web search or another app in the middle of the page in
  /// view, and offers more pages if it has no room for all of it. [cut] says
  /// the text was too long to take whole. With [tell], as on phones where web
  /// search covers the pages, says where it went.
  void _addText(
    String text, {
    required bool cut,
    bool tell = false,
    PageLink? link,
  }) {
    final viewModel = context.read<EditorViewModel>();
    final point = _scroller.currentState?.middleOfPage(viewModel.currentPage);
    if (point == null || point.index >= viewModel.pages.length) return;
    final page = viewModel.pages[point.index];
    // Page points to a logical pixel.
    final scale = page.width / point.pageSize.width;
    final rest = viewModel.addTextBlock(
      page,
      point.offset * scale,
      text,
      link: link,
    );
    if (rest.isNotEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              "Page ${point.index + 1} is full, but there's more text.",
            ),
            persist: false,
            duration: const Duration(seconds: 10),
            action: SnackBarAction(
              label: 'Add pages',
              onPressed: () =>
                  _addPagesOfText(page, rest, cut: cut, tell: tell),
            ),
          ),
        );
    } else if (tell) {
      _tellAdded('Text added to page ${point.index + 1}.');
    }
  }

  /// Puts [text], which [after] had no room for, on new pages after it.
  void _addPagesOfText(
    PageInk after,
    String text, {
    required bool cut,
    required bool tell,
  }) {
    // The message stays a while after the notebook is closed.
    if (!mounted) return;
    final viewModel = context.read<EditorViewModel>();
    final (:first, :count) = viewModel.addPagesOfText(after, text);
    // Scroll once the new pages are laid out.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scroller.currentState?.showPage(first),
    );
    final where = count == 1
        ? 'page ${first + 1}'
        : 'pages ${first + 1} to ${first + count}';
    final message = cut
        ? 'More is on $where. The text was too long to add all of it.'
        : 'The rest is on $where.';
    if (tell) {
      _tellAdded(message);
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  /// Says [message] over web search on phones, with a way back to the page.
  void _tellAdded(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          persist: false,
          duration: const Duration(seconds: 6),
          action: SnackBarAction(
            label: 'Show',
            onPressed: () {
              final route = _browserRoute;
              if (mounted && route != null && route.isCurrent) {
                Navigator.of(context).pop();
              }
            },
          ),
        ),
      );
  }

  /// Makes a PDF of the notebook and offers it to other apps, where it can
  /// also be saved to a folder.
  Future<void> _exportPdf(EditorViewModel viewModel) =>
      _share(viewModel.exportPdf, mimeType: 'application/pdf', what: 'the PDF');

  /// Makes an image of the page being viewed and offers it to other apps,
  /// for people without this one.
  Future<void> _sharePageImage(EditorViewModel viewModel) => _share(
    viewModel.exportPageImage,
    mimeType: 'image/png',
    what: 'the image',
  );

  /// Makes a file with [make] and offers it to other apps. Says if making
  /// or sharing [what] fails.
  Future<void> _share(
    Future<String> Function() make, {
    required String mimeType,
    required String what,
  }) async {
    final viewModel = context.read<EditorViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    final screen = MediaQuery.sizeOf(context);
    // Tablets show the share sheet as a bubble pointing at the menu.
    final menu = Rect.fromLTWH(
      screen.width - 48,
      MediaQuery.paddingOf(context).top,
      48,
      kToolbarHeight,
    );
    final String path;
    try {
      path = await make();
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      messenger.showSnackBar(SnackBar(content: Text("Couldn't make $what.")));
      return;
    }
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(path, mimeType: mimeType)],
          subject: viewModel.notebook?.title,
          sharePositionOrigin: menu,
        ),
      );
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      messenger.showSnackBar(SnackBar(content: Text("Couldn't share $what.")));
    }
  }

  Future<void> _startRecording(EditorViewModel viewModel) async {
    if (viewModel.recordsElsewhere) return tellRecordsElsewhere(context);
    // It'd be in the recording.
    if (_reading != null) _stopReading();
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (!await viewModel.startRecording()) {
        messenger.showSnackBar(
          SnackBar(
            persist: false,
            duration: const Duration(seconds: 8),
            content: const Text(
              'To record, allow LockIn Z to use the microphone.',
            ),
            action: SnackBarAction(
              label: 'Settings',
              onPressed: viewModel.openPermissionSettings,
            ),
          ),
        );
      }
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            "Couldn't start recording. Another app may be using the "
            'microphone.',
          ),
        ),
      );
    }
  }

  void _explainNoSound(NoSoundReason reason) {
    ScaffoldMessenger.of(context)
      // Matters more than what's shown now.
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: Text(switch (reason) {
            NoSoundReason.call =>
              "You're on a call, so your recording has no sound. Only the "
                  'call can use the microphone until it ends.',
            NoSoundReason.unknown =>
              'Your recording has no sound. Another app may be using the '
                  'microphone, or microphone access is turned off in quick '
                  'settings.',
          }),
        ),
      );
  }

  Future<void> _stopRecording(EditorViewModel viewModel) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final recording = await viewModel.stopRecording();
      if (recording == null) return;
      messenger.showSnackBar(
        SnackBar(
          // Goes away by itself, so it doesn't hold back later messages.
          persist: false,
          duration: const Duration(seconds: 6),
          content: const Text('Recording saved.'),
          action: SnackBarAction(
            label: 'Play',
            onPressed: () => _listen(viewModel, recording),
          ),
        ),
      );
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            "Couldn't finish the recording. It will be finished the next "
            'time you open this notebook.',
          ),
        ),
      );
    }
  }

  Future<void> _pauseRecording(EditorViewModel viewModel) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await viewModel.pauseRecording();
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't pause the recording.")),
      );
    }
  }

  Future<void> _resumeRecording(EditorViewModel viewModel) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await viewModel.resumeRecording();
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't resume recording.")),
      );
    }
  }

  Future<void> _listen(EditorViewModel viewModel, Recording recording) async {
    // A "Play" snack bar can outlast the editor.
    if (!mounted) return;
    if (viewModel.recordsElsewhere) return tellRecordsElsewhere(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await viewModel.listen(recording);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't play the recording.")),
      );
    }
  }

  void _showRecordings(EditorViewModel viewModel) {
    showSheet<void>(
      context,
      builder: (sheetContext) => RecordingsSheet(
        viewModel: viewModel,
        onPlay: (recording) {
          Navigator.pop(sheetContext);
          _listen(viewModel, recording);
        },
        onDelete: (recording) =>
            _deleteRecording(sheetContext, viewModel, recording),
      ),
    );
  }

  Future<void> _deleteRecording(
    BuildContext sheetContext,
    EditorViewModel viewModel,
    Recording recording,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await ask(
      sheetContext,
      title: 'Delete this recording?',
      text: "The ink written during it stays. This can't be undone.",
      yes: 'Delete',
    );
    if (!confirmed) return;
    try {
      await viewModel.deleteRecording(recording);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace);
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't delete the recording.")),
      );
    }
  }

  void _reportError(Object error, StackTrace stackTrace) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'editor',
        ),
      );

  /// Shows the page asked for once the pages are laid out, which takes a
  /// frame or two after they load.
  void _showInitialPage({required int tries}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final scroller = _scroller.currentState;
      final page = widget.initialPage;
      if (!mounted || page == null) return;
      if (scroller != null && scroller.middleOfPage(page) != null) {
        scroller.showPage(page);
        if (widget.find.isNotEmpty) _openFind(words: widget.find, from: page);
      } else if (tries > 1) {
        _showInitialPage(tries: tries - 1);
      }
    });
  }

  void _addPage(EditorViewModel viewModel) {
    final index = viewModel.addPage();
    // Scroll once the new page is laid out.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scroller.currentState?.showPage(index),
    );
  }

  Future<void> _openPageDesigns(EditorViewModel viewModel) async {
    final index = await showPageDesignsSheet(context, viewModel);
    if (index == null || !mounted) return;
    // Scroll once the new page is laid out.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scroller.currentState?.showPage(index),
    );
  }

  /// Opens the find bar, which looks for [words] at once if there are any and
  /// shows the first match from the page at [from] on.
  void _openFind({String words = '', int from = 0}) {
    if (_finder != null) return;
    final search = context.read<SearchRepository?>();
    if (search == null) return;
    final viewModel = context.read<EditorViewModel>();
    final finder = FindViewModel(
      searchRepository: search,
      notebookId: viewModel.notebookId,
      pages: () => viewModel.pages,
      contentOf: viewModel.contentOf,
      changes: viewModel.pagesChanged,
      query: words,
      from: from,
    );
    _finderMatches = finder.toShow.listen(_showMatch);
    setState(() => _finder = finder);
  }

  /// Shows [match] on its page, or the page if nobody knows where on it that
  /// is.
  Future<void> _showMatch(MatchToShow match) async {
    // The find bar first gets as high as what it says about the match, and
    // then the pages are told how much of them it covers.
    await WidgetsBinding.instance.endOfFrame;
    await WidgetsBinding.instance.endOfFrame;
    final scroller = _scroller.currentState;
    if (!mounted || scroller == null) return;
    if (match.part case final part?) {
      scroller.showPart(match.page, part);
    } else {
      scroller.showPage(match.page);
    }
  }

  void _closeFind() {
    unawaited(_finderMatches?.cancel());
    _finder?.dispose();
    setState(() {
      _finder = null;
      _finderMatches = null;
      _findBarHeight = 0;
    });
  }

  /// Opens the zoom box where the user is, or closes it.
  Future<void> _toggleZoomBox(EditorViewModel viewModel) async {
    if (_zoomBox != null) return _closeZoomBox();
    final repository = context.read<SettingsRepository>();
    final settings = await repository.zoomBox();
    if (!mounted || _zoomBox != null || viewModel.pages.isEmpty) return;
    final zoomBox = ZoomBoxViewModel(
      settingsRepository: repository,
      pages: () => viewModel.pages,
      settings: settings,
    );
    _zoomBoxPage = null;
    _zoomBoxMoves = zoomBox.moves.listen((_) => _showZoomFrame(zoomBox));
    _bringZoomBox(zoomBox, viewModel);
    setState(() => _zoomBox = zoomBox);
  }

  void _closeZoomBox() {
    unawaited(_zoomBoxMoves?.cancel());
    _zoomBox?.dispose();
    setState(() {
      _zoomBox = null;
      _zoomBoxMoves = null;
    });
  }

  /// Puts [zoomBox] on the page in view.
  void _bringZoomBox(ZoomBoxViewModel zoomBox, EditorViewModel viewModel) {
    final index = viewModel.currentPage;
    final page = viewModel.pages[index];
    final part = _scroller.currentState?.partInView(index);
    zoomBox.openOn(
      page,
      inView: part == null
          ? null
          : Rect.fromLTRB(
              part.left * page.width,
              part.top * page.height,
              part.right * page.width,
              part.bottom * page.height,
            ),
    );
  }

  /// Scrolls the pages along with [zoomBox], so what's written in it shows
  /// on them.
  void _showZoomFrame(ZoomBoxViewModel zoomBox) {
    final (page, frame) = (zoomBox.page, zoomBox.frame);
    final scroller = _scroller.currentState;
    if (page == null || frame == null || scroller == null) return;
    // A page it goes on to shows from its top.
    final turned = _zoomBoxPage != null && _zoomBoxPage != page.pageId;
    _zoomBoxPage = page.pageId;
    if (zoomBox.isHeld) return;
    final index = zoomBox.pageIndex;
    if (turned) scroller.showPage(index);
    scroller.reveal(index, frame.share);
  }

  /// The page at [globalPosition], or else the one [zoomBox] is on, and
  /// where on it that is, in points.
  (PageInk, Offset)? _pageUnder(
    Offset globalPosition,
    ZoomBoxViewModel zoomBox,
    EditorViewModel viewModel,
  ) {
    final scroller = _scroller.currentState;
    final point =
        scroller?.pointAt(globalPosition) ??
        scroller?.pointOnPage(zoomBox.pageIndex, globalPosition);
    if (point == null || point.index >= viewModel.pages.length) return null;
    final page = viewModel.pages[point.index];
    return (page, point.offset * (page.width / point.pageSize.width));
  }

  /// What the last quick touch did, shown for a moment.
  String? _touchHint;
  Timer? _touchHintTimer;

  /// Does what [touch] is set to do, and says so for a moment.
  void _onQuickTouch(QuickTouch touch, EditorViewModel viewModel) {
    if (_ruler?.wasTouchedLast ?? false) return;
    final action = viewModel.quickTouches[touch];
    final page = viewModel.currentPage;
    final done = switch (action) {
      QuickTouchAction.nothing => false,
      QuickTouchAction.undo => viewModel.canUndo && _run(viewModel.undo),
      QuickTouchAction.redo => viewModel.canRedo && _run(viewModel.redo),
      QuickTouchAction.eraser => _run(
        () => viewModel.switchTool(EditorTool.eraser),
      ),
      QuickTouchAction.lasso => _run(
        () => viewModel.switchTool(EditorTool.lasso),
      ),
      QuickTouchAction.lastTool => _run(viewModel.switchToToolBefore),
      QuickTouchAction.hand => _run(
        () => viewModel.setDrawWithFinger(!viewModel.drawWithFinger),
      ),
      QuickTouchAction.nextPage =>
        page + 1 < viewModel.pages.length &&
            _run(() => _scroller.currentState?.showPage(page + 1)),
      QuickTouchAction.previousPage =>
        page > 0 && _run(() => _scroller.currentState?.showPage(page - 1)),
      QuickTouchAction.allPages => _run(_openPageOverview),
      QuickTouchAction.zoomBox => _run(() => _toggleZoomBox(viewModel)),
    };
    if (!done) return;
    unawaited(HapticFeedback.selectionClick());
    final hint = switch (action) {
      QuickTouchAction.eraser || QuickTouchAction.lasso => viewModel.tool.label,
      QuickTouchAction.lastTool => viewModel.tool.label,
      QuickTouchAction.hand =>
        viewModel.drawWithFinger ? 'Finger draws' : 'Finger scrolls',
      _ => action.label,
    };
    setState(() => _touchHint = hint);
    _touchHintTimer?.cancel();
    _touchHintTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _touchHint = null);
    });
  }

  static bool _run(void Function() action) {
    action();
    return true;
  }

  Future<void> _openPageOverview() async {
    final index = await showPageOverview(context);
    if (index == null || !mounted) return;
    _scroller.currentState?.showPage(index);
  }

  Future<void> _deletePage(EditorViewModel viewModel) async {
    final page = viewModel.pages[viewModel.currentPage];
    final confirmed = await ask(
      context,
      title: 'Delete page ${viewModel.currentPage + 1}?',
      text: "Everything on it will be deleted. This can't be undone.",
      yes: 'Delete',
    );
    if (confirmed) viewModel.deletePage(page);
  }

  void _explainPenMode() {
    final viewModel = context.read<EditorViewModel>();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        persist: false,
        duration: const Duration(seconds: 8),
        content: const Text(
          'Pen detected. Fingers no longer draw, so your hand can rest on '
          'the screen.',
        ),
        action: SnackBarAction(
          label: 'Let fingers draw',
          onPressed: () => viewModel.setDrawWithFinger(true),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<EditorViewModel>();
    final notebook = viewModel.notebook;
    final isPhone = WindowSize.of(context) == WindowSize.compact;
    if (_initialPageWaiting && !viewModel.isLoading) {
      _initialPageWaiting = false;
      _showInitialPage(tries: 3);
    }
    // The device's, so they don't jump as another notebook takes more room.
    final screen =
        SideBySide.maybeOf(context)?.screen ?? WindowSize.of(context);
    final place =
        viewModel.toolBar.place ??
        (screen == WindowSize.compact ? ToolBarPlace.bottom : ToolBarPlace.top);

    final Widget body;
    var canEdit = false;
    final browserFloats = context.select<BrowserViewModel, bool>(
      (browser) => browser.floats,
    );
    final showBrowser = _browserOpen && (browserFloats || !_browserCovers);
    final browserBeside = showBrowser && !browserFloats;
    if (viewModel.isLoading) {
      // Loading from the local database takes a moment at most, so show
      // nothing rather than a spinner that would only flash.
      body = const SizedBox.shrink();
    } else if (viewModel.hasError) {
      body = const Center(child: Text("Couldn't open this notebook."));
    } else if (notebook == null || viewModel.pages.isEmpty) {
      body = const Center(child: Text('This notebook no longer exists.'));
    } else {
      canEdit = true;
      final pages = viewModel.pages;
      final overPages = Stack(
        children: [
          Positioned.fill(
            child: Listener(
              onPointerDown: (_) => _finder?.pagesTouched(),
              child: PageScroller(
                key: _scroller,
                pageAspectRatios: [
                  for (final page in pages) page.width / page.height,
                ],
                pageKey: (index) => ValueKey(pages[index].pageId),
                pageColumns: viewModel.twoPages && _isWide(context)
                    ? viewModel.pageColumns
                    : null,
                margin: isPhone ? 12 : 32,
                panWithOneFinger: !viewModel.drawWithFinger,
                holdsFingers: () =>
                    viewModel.dragsWithFinger ||
                    (_zoomBox?.isHeld ?? false) ||
                    (_ruler?.isHeld ?? false),
                pens: _pens,
                quickTouches: viewModel.quickTouches.used,
                onQuickTouch: (touch) => _onQuickTouch(touch, viewModel),
                onCurrentPageChanged: viewModel.setCurrentPage,
                coveredTop: _findBarHeight,
                pageBuilder: (context, index) =>
                    _pageCanvas(viewModel, pages[index]),
                overlayBuilder: _zoomBox == null && _ruler == null
                    ? null
                    : (context, view, pageRect) => Stack(
                        children: [
                          if (_ruler case final ruler?)
                            Positioned.fill(
                              child: RulerOverPages(
                                ruler: ruler,
                                view: view,
                                pointSize: _pointSize(viewModel, pageRect),
                                onClose: _toggleRuler,
                              ),
                            ),
                          if (_zoomBox case final zoomBox?)
                            Positioned.fill(
                              child: ZoomFrameOnPage(
                                zoomBox: zoomBox,
                                view: view,
                                pageRect: pageRect,
                                pageAt: (at) =>
                                    _pageUnder(at, zoomBox, viewModel),
                                scrollBy: (distance) =>
                                    _scroller.currentState?.scrollBy(distance),
                              ),
                            ),
                        ],
                      ),
              ),
            ),
          ),
          if (viewModel.isExporting)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(),
            ),
          if (viewModel.isRecording)
            Positioned(
              top: 8,
              left: 12,
              child: IgnorePointer(
                child: _RecordingTime(
                  recordedTime: () => viewModel.recordedTime,
                  paused: viewModel.isRecordingPaused,
                  silent: viewModel.noSound != null,
                ),
              ),
            ),
          // A binder planner's tabs run along the top of its pages, so the
          // page number keeps out of their way at the bottom.
          Positioned(
            top: viewModel.plannerHasTabs ? null : 0,
            right: viewModel.plannerHasTabs ? null : 4,
            bottom: viewModel.plannerHasTabs ? 0 : null,
            left: viewModel.plannerHasTabs ? 4 : null,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // A phone's top bar has no room for it.
                if (isPhone && _shared?.side != NotebookSide.second)
                  const StudyTimerButton(onlyWhenActive: true, floating: true),
                IgnorePointer(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: FloatingPill(
                      text: '${viewModel.currentPage + 1} / ${pages.length}',
                      spoken:
                          'Page ${viewModel.currentPage + 1} of '
                          '${pages.length}',
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (viewModel.isPlanner && !viewModel.plannerHasTabs)
            Positioned(
              top: 48,
              bottom: 8,
              right: 0,
              child: Center(child: PlannerTabs(viewModel: viewModel)),
            )
          // A binder planner's own tabs are down the page's edge, so these
          // keep out of their way at the bottom.
          else if (viewModel.isPlanner && viewModel.plannerIsDated)
            Positioned(
              bottom: 96,
              right: 0,
              child: PlannerTabs(viewModel: viewModel),
            ),
          if (_finder case final finder?)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Measured(
                onSize: (size) => setState(() => _findBarHeight = size.height),
                child: ChangeNotifierProvider.value(
                  value: finder,
                  child: FindBar(
                    onReplace: (find) => unawaited(_replace(viewModel, find)),
                    onClose: _closeFind,
                  ),
                ),
              ),
            ),
          if (place == ToolBarPlace.floating)
            Positioned.fill(
              child: FloatingToolBar(
                viewModel: viewModel,
                onShortcut: (shortcut) => _runShortcut(shortcut, viewModel),
              ),
            ),
          if (viewModel.imagesDraggedOver)
            const Positioned.fill(child: IgnorePointer(child: _DropHint())),
          if (_touchHint case final hint?)
            Positioned(
              top: 8,
              left: 12,
              right: 12,
              child: IgnorePointer(child: Center(child: _TouchHint(hint))),
            ),
          if (viewModel.pickingColor)
            Positioned(
              top: 8,
              left: 12,
              right: 12,
              child: Center(
                child: _PickColorHint(onCancel: viewModel.cancelPickingColor),
              ),
            ),
          if (_reading case final reading?)
            Positioned(
              left: 12,
              right: 12,
              // Above the bar of what's selected or copied.
              bottom: viewModel.hasSelection || viewModel.offersPaste ? 84 : 12,
              child: Center(
                child: ReadingBar(reading: reading, onClose: _stopReading),
              ),
            ),
          if (viewModel.hasSelection)
            Positioned(
              left: 12,
              right: 12,
              bottom: 16,
              child: Center(child: SelectionBar(viewModel: viewModel)),
            )
          else if (viewModel.offersPaste && canEdit)
            Positioned(
              left: 12,
              right: 12,
              bottom: 16,
              child: Center(
                child: PasteBar(
                  onPaste: () => _pasteCopy(viewModel),
                  onClose: viewModel.forgetCopy,
                ),
              ),
            )
          else if (_zoomBox case final zoomBox?)
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: ListenableBuilder(
                listenable: zoomBox,
                builder: (context, _) => zoomBox.isInView
                    ? const SizedBox.shrink()
                    : Center(
                        child: FilledButton.icon(
                          icon: const Icon(LucideIcons.scanSearch),
                          label: const Text('Bring the zoom box here'),
                          onPressed: () => _bringZoomBox(zoomBox, viewModel),
                        ),
                      ),
              ),
            ),
          if (showBrowser && browserFloats)
            Positioned.fill(child: _browserWindow()),
        ],
      );
      final onLeft = place == ToolBarPlace.left;
      final onRight = place == ToolBarPlace.right;
      final sideBar = _SideToolBar(
        viewModel: viewModel,
        onLeft: onLeft,
        onShortcut: (shortcut) => _runShortcut(shortcut, viewModel),
      );
      body = LayoutBuilder(
        builder: (context, constraints) {
          // Room for the pages and web search.
          final room =
              constraints.maxWidth -
              (onLeft || onRight ? toolBarThickness : 0) -
              _PanelHandle.width;
          double widthFor(double share) => clampDouble(
            room * share,
            _minBrowserWidth,
            math.max(_minBrowserWidth, room - _minPagesWidth),
          );
          final browserWidth = widthFor(_browserShare);
          return Row(
            // Left is left in right-to-left languages too.
            textDirection: TextDirection.ltr,
            children: [
              if (onLeft) sideBar,
              Expanded(
                child: SafeArea(
                  top: false,
                  left: !onLeft,
                  right: !onRight && !browserBeside,
                  child: overPages,
                ),
              ),
              if (onRight) sideBar,
              if (browserBeside) ...[
                _PanelHandle(
                  // From the width now, not when last laid out, as a finger
                  // moves more often than the screen is drawn.
                  onDrag: (dx) => setState(
                    () => _browserShare = clampDouble(
                      (widthFor(_browserShare) - dx) / room,
                      0.2,
                      0.8,
                    ),
                  ),
                ),
                SizedBox(
                  width: browserWidth,
                  child: Listener(
                    onPointerDown: (_) => _touchInBrowser = true,
                    child: Material(
                      color: Theme.of(context).colorScheme.surface,
                      child: SafeArea(
                        top: false,
                        left: false,
                        child: BrowserView(
                          onPicture: (picture) =>
                              _addWebPicture(picture, tell: false),
                          onText: (text, {required cut}) =>
                              _addText(text, cut: cut),
                          onDrop: _dropWebPicture,
                          onFloat: () => _floatBrowser(true),
                          onClose: _closeBrowser,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      );
    }

    // Keyboard shortcuts for tablets with keyboards: Ctrl+Z, Ctrl+Y and
    // Ctrl+Shift+Z, and Ctrl+X, Ctrl+C and Ctrl+V to cut, copy and paste, or
    // Cmd on Apple devices, and Delete or Backspace for what's selected.
    void paste() {
      if (canEdit) unawaited(_paste(viewModel));
    }

    void copy() => unawaited(copySelection(context, viewModel));
    void cut() => unawaited(copySelection(context, viewModel, cut: true));

    return _EditorKeys(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyX, control: true): cut,
        const SingleActivator(LogicalKeyboardKey.keyX, meta: true): cut,
        const SingleActivator(LogicalKeyboardKey.keyC, control: true): copy,
        const SingleActivator(LogicalKeyboardKey.keyC, meta: true): copy,
        const SingleActivator(LogicalKeyboardKey.keyV, control: true): paste,
        const SingleActivator(LogicalKeyboardKey.keyV, meta: true): paste,
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            viewModel.pickingColor
            ? viewModel.cancelPickingColor()
            : viewModel.clearSelection(),
        const SingleActivator(LogicalKeyboardKey.delete):
            viewModel.deleteSelection,
        const SingleActivator(LogicalKeyboardKey.backspace):
            viewModel.deleteSelection,
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true):
            viewModel.undo,
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true):
            viewModel.undo,
        const SingleActivator(LogicalKeyboardKey.keyY, control: true):
            viewModel.redo,
        const SingleActivator(
          LogicalKeyboardKey.keyZ,
          control: true,
          shift: true,
        ): viewModel.redo,
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true, shift: true):
            viewModel.redo,
      },
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        // Back goes back on web search beside or over the pages, when it was
        // touched last. Over them, it closes it in the end.
        child: PopScope(
          canPop: !showBrowser,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            final browser = context.read<BrowserViewModel>();
            if (_browserTouched && browser.canGoBack) {
              browser.goBack();
            } else if (_browserTouched && browserFloats) {
              _closeBrowser();
            } else {
              Navigator.of(context).pop();
            }
          },
          child: Listener(
            onPointerDown: (_) {
              _calculator?.pageTouched(this, _addCalculation);
              _browserTouched = _touchInBrowser;
              _touchInBrowser = false;
              // Keys work on the pages again, after the web page or its
              // address box had them, or the notebook beside this one.
              if (showBrowser && !_browserTouched && !_focus.hasPrimaryFocus ||
                  _shared != null && !_focus.hasFocus) {
                _focus.requestFocus();
              }
            },
            child: _scaffold(
              context,
              viewModel,
              body,
              canEdit,
              isPhone,
              place,
              showBrowser,
            ),
          ),
        ),
      ),
    );
  }

  void _closeBrowser() => setState(() => _browserOpen = false);

  /// Web search in a small window over the pages.
  Widget _browserWindow() => Consumer<BrowserViewModel>(
    builder: (context, browser, view) => Listener(
      behavior: HitTestBehavior.deferToChild,
      onPointerDown: (_) => _touchInBrowser = true,
      child: FloatingWindow(
        name: 'web search',
        place: browser.window,
        onPlaced: browser.setWindow,
        smallest: const Size(260, 260),
        start: [
          IconButton(
            tooltip: _browserCovers
                ? 'Fill the screen'
                : 'Put it beside the page',
            icon: Icon(
              _browserCovers ? LucideIcons.maximize2 : LucideIcons.panelRight,
            ),
            onPressed: () => _floatBrowser(false),
          ),
        ],
        end: [
          IconButton(
            tooltip: 'Close web search',
            icon: const Icon(LucideIcons.x),
            onPressed: _closeBrowser,
          ),
        ],
        child: view!,
      ),
    ),
    child: BrowserView(
      onPicture: (picture) => _addWebPicture(picture, tell: false),
      onText: (text, {required cut}) => _addText(text, cut: cut),
      onDrop: _dropWebPicture,
    ),
  );

  /// The narrowest web search and pages get beside each other.
  static const _minBrowserWidth = 320.0;
  static const _minPagesWidth = 280.0;

  bool _canRead(BuildContext context) =>
      (context.read<PhoneVoice?>()?.isAvailable ?? false) &&
      context.read<NotebookTextRepository?>() != null;

  /// Reads the pages aloud from the one in view on, or stops.
  void _toggleReading(EditorViewModel viewModel) {
    if (_reading != null) return _stopReading();
    if (!_canRead(context) || viewModel.pages.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    if (viewModel.isRecording) {
      // It'd be in the recording.
      messenger.showSnackBar(
        const SnackBar(content: Text('Stop recording first.')),
      );
      return;
    }
    final from = viewModel.currentPage;
    var at = from;
    final reading = ReadingViewModel(
      voice: context.read(),
      settings: context.read(),
      source: PagesReading(
        texts: context.read(),
        notebookId: viewModel.notebookId,
        pageIds: () => [for (final page in viewModel.pages) page.pageId],
        save: () => viewModel.saved,
      ),
      from: from,
      // The page stays as the user has it while it's the same one.
      onPart: (index) {
        if (index != at) _scroller.currentState?.showPage(index);
        at = index;
      },
      onEnd: (why) {
        if (!mounted) return;
        _stopReading();
        if (readingEndText(why) case final text?) {
          messenger.showSnackBar(SnackBar(content: Text(text)));
        }
      },
    );
    setState(() => _reading = reading);
  }

  void _stopReading() {
    final reading = _reading;
    setState(() => _reading = null);
    reading?.dispose();
  }

  void _toggleRuler() {
    final ruler = _ruler;
    setState(() => _ruler = ruler == null ? RulerViewModel() : null);
    ruler?.dispose();
  }

  /// How big a point of the page in view is on the screen.
  double _pointSize(
    EditorViewModel viewModel,
    Rect? Function(int index) pageRect,
  ) {
    final index = viewModel.currentPage;
    final page = pageRect(index);
    return page == null ? 1 : page.width / viewModel.pages[index].width;
  }

  Widget _pageCanvas(EditorViewModel viewModel, PageInk page) => ShownPage(
    viewModel: viewModel,
    page: page,
    child: PageCanvas(
      ink: page,
      pictures: viewModel.pictures,
      plannerFill: viewModel.plannerFill,
      finder: _finder,
      onPointerDown: (pointer) {
        // The hand of a pen that writes in the notebook beside this one.
        if (pointer.kind == PointerDeviceKind.touch && _pens.isDown) return;
        final ruler = _ruler;
        // Fingers on it move it.
        if (ruler?.holds(pointer.pointer) ?? false) return;
        ruler?.wasTouchedLast = false;
        final at = _scroller.currentState?.pageRect(
          viewModel.pages.indexOf(page),
        );
        viewModel.pointerDown(
          page,
          pointer,
          ruler: at == null ? null : ruler?.on(at, page.width),
        );
      },
      onPointerMove: (pointer, at) {
        final (onPage, carried) = _follow(viewModel, page, pointer, at);
        if (carried case (final next, final onNext)) {
          viewModel.pointerCrossed(onPage, next, onNext);
        } else {
          viewModel.pointerMove(onPage);
        }
      },
      onPointerUp: (pointer, at) =>
          viewModel.pointerUp(_follow(viewModel, page, pointer, at).$1),
      onPointerCancel: viewModel.pointerCancel,
    ),
  );

  /// [pointer], which touched [touched], as it is on the page its gesture
  /// is on now; and when it has moved onto another page and the gesture
  /// carries on there, that page and the pointer on it.
  (InkPointer, (PageInk, InkPointer)?) _follow(
    EditorViewModel viewModel,
    PageInk touched,
    InkPointer pointer,
    Offset at,
  ) {
    final scroller = _scroller.currentState;
    final pages = viewModel.pages;
    final current = viewModel.gesturePageOf(pointer.pointer) ?? touched;
    if (scroller == null) return (pointer, null);
    InkPointer on(PageInk page, PagePoint point) {
      final scale = point.pageSize.width / page.width;
      return pointer.onAnotherPage(
        point.offset.dx / scale,
        point.offset.dy / scale,
        scale,
      );
    }

    final onCurrent = current == touched
        ? pointer
        : switch (scroller.pointOnPage(pages.indexOf(current), at)) {
            final point? => on(current, point),
            null => pointer,
          };
    if (!viewModel.carriesAcross(pointer.pointer)) return (onCurrent, null);
    final under = scroller.pointAt(at);
    if (under == null || under.index >= pages.length) return (onCurrent, null);
    final next = pages[under.index];
    if (next == current) return (onCurrent, null);
    return (onCurrent, (next, on(next, under)));
  }

  Widget _scaffold(
    BuildContext context,
    EditorViewModel viewModel,
    Widget body,
    bool canEdit,
    bool isPhone,
    ToolBarPlace place,
    bool showBrowser,
  ) {
    final notebook = viewModel.notebook;
    void onShortcut(ToolBarShortcut shortcut) =>
        _runShortcut(shortcut, viewModel);
    final PreferredSizeWidget levelBar = isPhone
        ? CompactToolBar(viewModel: viewModel, onShortcut: onShortcut)
        : WideToolBar(viewModel: viewModel, onShortcut: onShortcut);
    final shared = _shared;
    // Between the phone's own bars, which are at its sides when it's held
    // that way.
    final width =
        MediaQuery.sizeOf(context).width -
        MediaQuery.paddingOf(context).horizontal;
    // Undo, redo, the menu and recording always have a place beside Back.
    // Where the others don't, such as on the narrowest phones while
    // recording, they're in the menu.
    final roomForMore =
        (width - kToolbarHeight) ~/ kMinInteractiveDimension -
        (viewModel.isRecording ? 5 : 4);
    final bookmarksInMenu = roomForMore < 1;
    final searchInMenu = roomForMore < 2;
    final name = notebook?.title ?? '';
    // A phone held upright has no room for it beside the buttons.
    final nameIsAbove = width < 500;
    final bar = AppBar(
      primary: !nameIsAbove,
      // Back leaves both.
      leading: shared?.side == NotebookSide.second
          ? IconButton(
              tooltip: 'Close this notebook',
              icon: const Icon(LucideIcons.x),
              onPressed: shared?.onClose,
            )
          : null,
      toolbarHeight: nameIsAbove ? kMinInteractiveDimension : null,
      scrolledUnderElevation: nameIsAbove ? 0 : null,
      title: nameIsAbove ? null : Text(name),
      actions: [
        if (!isPhone && shared?.side != NotebookSide.second)
          const StudyTimerButton(onlyWhenActive: true),
        if (canEdit && !searchInMenu)
          IconButton(
            tooltip: showBrowser ? 'Close web search' : 'Web search',
            isSelected: showBrowser,
            icon: const Icon(LucideIcons.globe),
            onPressed: _toggleBrowser,
          ),
        // On phones it's in the menu, and can go on the tool bar.
        if (!isPhone)
          if (SideBySide.maybeOf(context)?.onOpenAnother case final open?)
            IconButton(
              tooltip: 'Open another notebook',
              icon: const Icon(LucideIcons.columns2),
              onPressed: open,
            ),
        if (canEdit && viewModel.isRecording) ...[
          viewModel.isRecordingPaused
              ? IconButton(
                  tooltip: 'Resume recording',
                  icon: const Icon(LucideIcons.mic),
                  onPressed: () => _resumeRecording(viewModel),
                )
              : IconButton(
                  tooltip: 'Pause recording',
                  icon: const Icon(Icons.pause),
                  onPressed: () => _pauseRecording(viewModel),
                ),
          IconButton(
            tooltip: 'Stop recording',
            icon: Icon(
              Icons.stop_circle,
              color: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => _stopRecording(viewModel),
          ),
        ] else if (canEdit)
          IconButton(
            tooltip: 'Record',
            icon: const Icon(LucideIcons.mic),
            onPressed: () => _startRecording(viewModel),
          ),
        if (!bookmarksInMenu)
          IconButton(
            tooltip: 'Bookmarks',
            isSelected: viewModel.bookmarkOf(viewModel.currentPage) != null,
            icon: const Icon(LucideIcons.bookmark),
            selectedIcon: const Icon(LucideIcons.bookmarkCheck),
            onPressed: () => _showBookmarks(viewModel),
          ),
        IconButton(
          tooltip: 'Undo',
          icon: const Icon(LucideIcons.undo2),
          onPressed: viewModel.canUndo ? viewModel.undo : null,
        ),
        IconButton(
          tooltip: 'Redo',
          icon: const Icon(LucideIcons.redo2),
          onPressed: viewModel.canRedo ? viewModel.redo : null,
        ),
        PopupMenuButton<_MenuItem>(
          tooltip: 'More options',
          onSelected: (item) =>
              _onMenuItem(item, viewModel, place, isPhone: isPhone),
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: _MenuItem.study,
              child: MenuLabel(LucideIcons.graduationCap, 'Study guide'),
            ),
            const PopupMenuItem(
              value: _MenuItem.studyTimer,
              child: MenuLabel(LucideIcons.timer, 'Study timer'),
            ),
            if (canEdit && searchInMenu)
              const PopupMenuItem(
                value: _MenuItem.webSearch,
                child: MenuLabel(LucideIcons.globe, 'Web search'),
              ),
            if (bookmarksInMenu)
              const PopupMenuItem(
                value: _MenuItem.bookmarks,
                child: MenuLabel(LucideIcons.bookmark, 'Bookmarks'),
              ),
            ..._sideItems(shared),
            const PopupMenuDivider(),
            PopupMenuItem(
              value: _MenuItem.drawWithFinger,
              child: MenuLabel(
                LucideIcons.pointer,
                'Draw with finger',
                checked: viewModel.drawWithFinger,
              ),
            ),
            PopupMenuItem(
              value: _MenuItem.autoText,
              enabled: canEdit,
              child: MenuLabel(
                LucideIcons.scanText,
                'Writing to text',
                checked: viewModel.textPreferences.auto,
              ),
            ),
            PopupMenuItem(
              value: _MenuItem.zoomBox,
              enabled: canEdit,
              child: MenuLabel(
                LucideIcons.scanSearch,
                'Zoom box',
                checked: _zoomBox != null,
              ),
            ),
            const PopupMenuItem(
              value: _MenuItem.drawingSettings,
              child: MenuLabel(LucideIcons.settings2, 'Drawing settings'),
            ),
            PopupMenuItem(
              value: _MenuItem.toolBar,
              enabled: canEdit,
              child: const MenuLabel(LucideIcons.toolCase, 'Toolbar'),
            ),
            PopupMenuItem(
              value: _MenuItem.addPage,
              enabled: canEdit,
              child: const MenuLabel(LucideIcons.filePlus, 'Add page'),
            ),
            PopupMenuItem(
              value: _MenuItem.pageDesigns,
              enabled: canEdit,
              child: const MenuLabel(
                LucideIcons.layoutTemplate,
                'Page designs',
              ),
            ),
            PopupMenuItem(
              value: _MenuItem.find,
              enabled: canEdit && context.read<SearchRepository?>() != null,
              child: const MenuLabel(LucideIcons.search, 'Find in notebook'),
            ),
            PopupMenuItem(
              value: _MenuItem.pages,
              enabled: canEdit,
              child: const MenuLabel(LucideIcons.layoutGrid, 'All pages'),
            ),
            if (_isWide(context))
              PopupMenuItem(
                value: _MenuItem.twoPages,
                child: MenuLabel(
                  LucideIcons.bookOpen,
                  'Two pages side by side',
                  checked: viewModel.twoPages,
                ),
              ),
            PopupMenuItem(
              value: _MenuItem.deletePage,
              enabled: canEdit && viewModel.pages.length > 1,
              child: const MenuLabel(LucideIcons.fileX, 'Delete page'),
            ),
            PopupMenuItem(
              value: _MenuItem.paper,
              enabled: canEdit,
              child: const MenuLabel(LucideIcons.notebookText, 'Paper'),
            ),
            if (viewModel.plannerIsDated)
              PopupMenuItem(
                value: _MenuItem.dayPages,
                enabled: canEdit,
                child: const MenuLabel(LucideIcons.calendarCog, 'Day pages'),
              ),
            if (viewModel.plannerHasTabs)
              PopupMenuItem(
                value: _MenuItem.ownTabs,
                enabled: canEdit,
                child: const MenuLabel(LucideIcons.panelTop, 'Your tabs'),
              ),
            PopupMenuItem(
              value: _MenuItem.takePhoto,
              enabled: canEdit,
              child: const MenuLabel(LucideIcons.camera, 'Take a photo'),
            ),
            PopupMenuItem(
              value: _MenuItem.scanPages,
              enabled: canEdit,
              child: const MenuLabel(LucideIcons.scanText, 'Scan pages'),
            ),
            PopupMenuItem(
              value: _MenuItem.insertImage,
              enabled: canEdit,
              child: const MenuLabel(LucideIcons.imagePlus, 'Insert image'),
            ),
            PopupMenuItem(
              value: _MenuItem.paste,
              enabled: canEdit,
              child: const MenuLabel(LucideIcons.clipboardPaste, 'Paste'),
            ),
            PopupMenuItem(
              value: _MenuItem.stickers,
              enabled: canEdit,
              child: const MenuLabel(LucideIcons.sticker, 'Stickers'),
            ),
            const PopupMenuItem(
              value: _MenuItem.calculator,
              child: MenuLabel(LucideIcons.calculator, 'Calculator'),
            ),
            PopupMenuItem(
              value: _MenuItem.table,
              enabled: canEdit,
              child: const MenuLabel(LucideIcons.table, 'Add a table'),
            ),
            PopupMenuItem(
              value: _MenuItem.note,
              enabled: canEdit,
              child: const MenuLabel(
                LucideIcons.stickyNote,
                'Add a sticky note',
              ),
            ),
            PopupMenuItem(
              value: _MenuItem.contents,
              enabled: canEdit,
              child: const MenuLabel(
                LucideIcons.tableOfContents,
                'Contents page',
              ),
            ),
            PopupMenuItem(
              value: _MenuItem.link,
              enabled: canEdit,
              child: const MenuLabel(LucideIcons.link, 'Add a link'),
            ),
            if (_canRead(context))
              PopupMenuItem(
                value: _MenuItem.readAloud,
                enabled: canEdit,
                child: MenuLabel(
                  LucideIcons.volume2,
                  'Read aloud',
                  checked: _reading != null,
                ),
              ),
            PopupMenuItem(
              value: _MenuItem.ruler,
              enabled: canEdit,
              child: MenuLabel(
                LucideIcons.ruler,
                'Ruler',
                checked: _ruler != null,
              ),
            ),
            PopupMenuItem(
              value: _MenuItem.laser,
              enabled: canEdit,
              child: MenuLabel(
                EditorTool.laser.icon,
                EditorTool.laser.label,
                checked: viewModel.tool == EditorTool.laser,
              ),
            ),
            PopupMenuItem(
              value: _MenuItem.recordings,
              enabled:
                  canEdit &&
                  viewModel.recordings.isNotEmpty &&
                  !viewModel.isRecording,
              child: const MenuLabel(LucideIcons.audioLines, 'Recordings'),
            ),
            PopupMenuItem(
              value: _MenuItem.versions,
              enabled: canEdit,
              child: const MenuLabel(LucideIcons.history, 'Version history'),
            ),
            PopupMenuItem(
              value: _MenuItem.exportPdf,
              enabled: canEdit && !viewModel.isExporting,
              child: const MenuLabel(LucideIcons.fileDown, 'Export PDF'),
            ),
            PopupMenuItem(
              value: _MenuItem.sharePageImage,
              enabled: canEdit && !viewModel.isExporting,
              child: const MenuLabel(LucideIcons.share2, 'Share page as image'),
            ),
            const PopupMenuItem(
              value: _MenuItem.feedback,
              child: MenuLabel(LucideIcons.messageSquareText, 'Send feedback'),
            ),
          ],
        ),
      ],
      bottom: canEdit && place == ToolBarPlace.top
          ? PreferredSize(
              preferredSize: levelBar.preferredSize,
              child: Center(child: levelBar),
            )
          : null,
    );
    final topBar = nameIsAbove
        ? nameAboveBar(context, name: name, bar: bar)
        : bar;
    final toolsBelow = place == ToolBarPlace.bottom;
    final zoomBox = canEdit ? _zoomBox : null;
    // Whatever is last keeps clear of the system's own bar.
    final below = [
      if (viewModel.isListening)
        MediaQuery.removePadding(
          context: context,
          removeBottom: toolsBelow || zoomBox != null,
          child: PlayerBar(viewModel: viewModel),
        ),
      if (toolsBelow)
        Material(
          color: Theme.of(context).colorScheme.surfaceContainer,
          child: SafeArea(
            top: false,
            bottom: zoomBox == null,
            child: SizedBox(
              height: levelBar.preferredSize.height,
              child: Center(child: levelBar),
            ),
          ),
        ),
    ];
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      appBar: topBar,
      body: body,
      // None rather than an empty one, which would let the pages reach
      // under the system's own bar.
      bottomNavigationBar: !canEdit || (below.isEmpty && zoomBox == null)
          ? null
          : zoomBox == null
          ? Column(mainAxisSize: MainAxisSize.min, children: below)
          : LayoutBuilder(
              builder: (context, constraints) => ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: math.max(
                    0,
                    constraints.maxHeight -
                        topBar.preferredSize.height -
                        MediaQuery.paddingOf(context).top,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ...below,
                    // Under the tools, so a hand that writes in it doesn't
                    // rest on them. It shares what's left with the pages.
                    Flexible(
                      child: LayoutBuilder(
                        builder: (context, left) => ZoomBox(
                          zoomBox: zoomBox,
                          editor: viewModel,
                          room: left.maxHeight,
                          pens: _pens,
                          onQuickTouch: (touch) =>
                              _onQuickTouch(touch, viewModel),
                          onClose: _closeZoomBox,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// The editor's keyboard shortcuts, as [CallbackShortcuts] has them, except
/// while a text box has the keyboard, such as web search's: it needs keys
/// like Backspace itself.
class _EditorKeys extends StatelessWidget {
  const _EditorKeys({required this.bindings, required this.child});

  final Map<ShortcutActivator, VoidCallback> bindings;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, event) {
        final typingIn = FocusManager.instance.primaryFocus?.context;
        if (typingIn != null &&
            (typingIn.widget is EditableText ||
                typingIn.findAncestorWidgetOfExactType<EditableText>() !=
                    null)) {
          return KeyEventResult.ignored;
        }
        for (final MapEntry(key: activator, value: callback)
            in bindings.entries) {
          if (activator.accepts(event, HardwareKeyboard.instance)) {
            callback();
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      },
      child: child,
    );
  }
}

/// The line between the pages and web search, dragged sideways to give
/// either more room.
class _PanelHandle extends StatelessWidget {
  const _PanelHandle({required this.onDrag});

  static const width = 16.0;

  /// Gets how far it was dragged right.
  final ValueChanged<double> onDrag;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (details) => onDrag(details.delta.dx),
        child: Semantics(
          label: 'Drag to resize web search',
          child: Container(
            width: width,
            color: colors.surfaceContainer,
            alignment: Alignment.center,
            child: Container(
              width: 4,
              height: 40,
              decoration: BoxDecoration(
                color: colors.outline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The tools along the left or right side of the pages.
class _SideToolBar extends StatelessWidget {
  const _SideToolBar({
    required this.viewModel,
    required this.onLeft,
    required this.onShortcut,
  });

  final EditorViewModel viewModel;
  final bool onLeft;
  final ShortcutAction onShortcut;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        left: onLeft,
        right: !onLeft,
        child: SizedBox(
          width: toolBarThickness,
          child: Center(
            child: CompactToolBar(
              viewModel: viewModel,
              onShortcut: onShortcut,
              axis: Axis.vertical,
              optionsSide: onLeft
                  ? ToolOptionsSide.right
                  : ToolOptionsSide.left,
            ),
          ),
        ),
      ),
    );
  }
}

/// Whether the screen is wide enough for two pages side by side: a tablet
/// held sideways.
bool _isWide(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width > size.height && size.width >= 840;
}

enum _MenuItem {
  study,
  studyTimer,
  webSearch,
  bookmarks,
  openAnother,
  showOther,
  swapSides,
  turnSides,
  closeSide,
  versions,
  pages,
  twoPages,
  find,
  drawWithFinger,
  autoText,
  zoomBox,
  readAloud,
  calculator,
  ruler,
  laser,
  drawingSettings,
  toolBar,
  addPage,
  pageDesigns,
  deletePage,
  paper,
  dayPages,
  ownTabs,
  takePhoto,
  scanPages,
  insertImage,
  paste,
  stickers,
  table,
  note,
  contents,
  link,
  recordings,
  exportPdf,
  sharePageImage,
  feedback,
}

/// Tells the user to tap ink to pick its color, with a way out.
/// What a quick touch did, such as "Undo".
class _TouchHint extends StatelessWidget {
  const _TouchHint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      elevation: 3,
      color: colors.inverseSurface,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(text, style: TextStyle(color: colors.onInverseSurface)),
      ),
    );
  }
}

class _PickColorHint extends StatelessWidget {
  const _PickColorHint({required this.onCancel});

  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      elevation: 3,
      color: colors.inverseSurface,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.pipette, color: colors.onInverseSurface),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Tap ink to pick its color',
                style: TextStyle(color: colors.onInverseSurface),
              ),
            ),
            TextButton(
              onPressed: onCancel,
              child: Text(
                'Cancel',
                style: TextStyle(color: colors.onInverseSurface),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows that images dragged over the pages from another app can be
/// dropped on them.
class _DropHint extends StatelessWidget {
  const _DropHint();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.08),
        border: Border.all(color: colors.primary, width: 3),
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.all(48),
          child: Material(
            elevation: 3,
            color: colors.inverseSurface,
            borderRadius: BorderRadius.circular(24),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.imagePlus, color: colors.onInverseSurface),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Drop on a page to add it',
                      style: TextStyle(color: colors.onInverseSurface),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How much the recording in progress holds, such as "● 4:05", or
/// "Paused 4:05", or "No sound 4:05" while the microphone gives none.
class _RecordingTime extends StatefulWidget {
  const _RecordingTime({
    required this.recordedTime,
    required this.paused,
    required this.silent,
  });

  final Duration Function() recordedTime;
  final bool paused;
  final bool silent;

  @override
  State<_RecordingTime> createState() => _RecordingTimeState();
}

class _RecordingTimeState extends State<_RecordingTime> {
  late final Timer _ticks;

  @override
  void initState() {
    super.initState();
    _ticks = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _ticks.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final time = clockText(widget.recordedTime());
    final (icon, label, spoken) = widget.paused
        ? (
            Icon(
              Icons.pause,
              size: 14,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            'Paused $time',
            'Recording paused, $time',
          )
        : widget.silent
        ? (
            Icon(LucideIcons.micOff, size: 14, color: theme.colorScheme.error),
            'No sound $time',
            'Recording without sound, $time',
          )
        : (
            Icon(Icons.circle, size: 10, color: theme.colorScheme.error),
            time,
            'Recording, $time',
          );
    return FloatingPill(icon: icon, text: label, spoken: spoken);
  }
}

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
import '../../../domain/models/notebook_file.dart';
import '../../../domain/models/plan_item.dart';
import '../../../domain/models/recording.dart';
import '../../../domain/models/side_by_side.dart';
import '../../../domain/models/tool_bar_preferences.dart';
import '../../../domain/models/tool_bars.dart';
import '../../../domain/models/tool_preferences.dart';
import '../../../routing/routes.dart';
import '../../alarms/widgets/alarm_switch.dart';
import '../../calculator/view_models/calculator_view_model.dart';
import '../../core/ask.dart';
import '../../core/clock_text.dart';
import '../../core/floating_pill.dart';
import '../../core/floating_window.dart';
import '../../core/guide.dart';
import '../../core/layout/window_size.dart';
import '../../core/measured.dart';
import '../../core/picture_files.dart';
import '../../core/sheet.dart';
import '../../core/title_name.dart';
import '../../core/try_or_tell.dart';
import '../../handwriting/widgets/handwriting_sheet.dart';
import '../../notebooks/widgets/share_choices.dart';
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
import '../ink/guide.dart';
import '../view_models/compass_view_model.dart';
import '../view_models/drawing_tool_view_model.dart';
import '../view_models/editor_view_model.dart';
import '../view_models/find_view_model.dart';
import '../view_models/page_ink.dart';
import '../view_models/protractor_view_model.dart';
import '../view_models/ruler_view_model.dart';
import '../view_models/zoom_box_view_model.dart';
import 'auto_text_sheet.dart';
import 'day_pages_sheet.dart';
import 'add_page_button.dart';
import 'compass.dart';
import 'drawing_settings.dart';
import 'drawing_tool_parts.dart';
import 'drawn_along_label.dart';
import 'own_tabs_sheet.dart';
import 'bookmarks_sheet.dart';
import 'editor_guide.dart';
import 'editor_menu.dart';
import 'floating_tool_bar.dart';
import 'options_card.dart';
import 'name_above_bar.dart';
import 'named_button.dart';
import 'page_canvas.dart';
import 'paste_bar.dart';
import 'pen_watch.dart';
import 'find_bar.dart';
import 'go_to_page_dialog.dart';
import 'page_designs_sheet.dart';
import 'link_picker.dart';
import 'page_overview.dart';
import 'planner_tabs.dart';
import 'page_scroller.dart';
import 'paper_sheet.dart';
import 'player_bar.dart';
import 'protractor.dart';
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

  /// The ruler, the protractor or the compass, while one is on the pages.
  DrawingToolViewModel? _drawingTool;
  StreamSubscription<void>? _zoomBoxMoves;
  String? _zoomBoxPage;

  /// Where pens are, on the pages and in the zoom box, and on a notebook
  /// beside this one.
  late final PenWatch _pens =
      context.getInheritedWidgetOfExactType<SideBySide>()?.pens ?? PenWatch();

  /// Stops a finger that draws, or that holds the ruler, when a pen lands.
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

  /// Where the things are that the guide lights.
  final _spots = GuideSpots();

  /// Whether [EditorScreen.initialPage] still needs showing.
  late bool _initialPageWaiting = widget.initialPage != null;

  @override
  void initState() {
    super.initState();
    final viewModel = context.read<EditorViewModel>();
    _calculator?.pageTouched(this, _addCalculation);
    _cancelFinger = () {
      viewModel.cancelFinger();
      if (_pens.lastAt case final at?) _drawingTool?.penLanded(at);
    };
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
        unawaited(_showAround(viewModel));
        return _addLostPhoto(viewModel);
      }),
    );
  }

  /// The room at the top between the phone's own bars, which are at its sides
  /// when it's held that way.
  static double _topWidth(BuildContext context) =>
      MediaQuery.sizeOf(context).width -
      MediaQuery.paddingOf(context).horizontal;

  /// How many of web search and the bookmarks have a place at the top. Undo,
  /// redo, the menu and recording always do, beside Back. Where the others
  /// don't, such as on the narrowest phones while recording, they're in the
  /// menu, web search first.
  static int _roomForMore(BuildContext context, EditorViewModel viewModel) =>
      (_topWidth(context) - kToolbarHeight) ~/ kMinInteractiveDimension -
      (viewModel.isRecording ? 5 : 4);

  /// Shows the user around, if this is the first notebook they open or Help
  /// was asked to.
  Future<void> _showAround(EditorViewModel viewModel) async {
    if (!mounted || _shared != null) return;
    await showGuide(
      context,
      spots: _spots,
      steps: editorGuide(
        isPlanner: viewModel.isPlanner,
        webIsInMenu: _roomForMore(context, viewModel) < 2,
      ),
      take: viewModel.takeGuide,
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
    _drawingTool?.dispose();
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

  /// Writing no longer becomes text, as its language isn't on this device,
  /// such as after settings came back from a backup.
  void _offerLanguage(EditorViewModel viewModel) {
    final language = handwritingLanguage(viewModel).name;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        persist: false,
        duration: const Duration(seconds: 10),
        content: Text(
          'Handwriting to text is off until you download $language.',
        ),
        action: SnackBarAction(
          label: 'Download',
          onPressed: () {
            if (mounted) unawaited(turnOnAutoText(context, viewModel));
          },
        ),
      ),
    );
  }

  void _showBookmarks(EditorViewModel viewModel) => showBookmarksSheet(
    context,
    viewModel,
    onMakeContents: () => unawaited(_makeContents(viewModel)),
    goTo: (index) => _scroller.currentState?.showPage(index),
  );

  /// What's in the notebook's menus, and what each thing there does. Without
  /// [canEdit] there are no pages. What has no room in the top bar is in ⋮.
  EditorMenuActions _menuActions(
    EditorViewModel viewModel, {
    bool canEdit = true,
    bool searchInMenu = false,
    bool bookmarksInMenu = false,
  }) {
    final shared = _shared;
    return EditorMenuActions(
      isThere: (item) => switch (item) {
        EditorMenuItem.webSearch => canEdit && searchInMenu,
        EditorMenuItem.bookmarks => bookmarksInMenu,
        EditorMenuItem.openAnother =>
          SideBySide.maybeOf(context)?.onOpenAnother != null,
        EditorMenuItem.showOther => shared?.onShowOther != null,
        EditorMenuItem.swapSides =>
          shared != null && shared.onShowOther == null,
        EditorMenuItem.turnSides => shared?.onTurn != null,
        EditorMenuItem.closeSide => shared != null,
        EditorMenuItem.readAloud => _canRead(context),
        EditorMenuItem.twoPages => _isWide(context),
        EditorMenuItem.dayPages => viewModel.plannerIsDated,
        EditorMenuItem.ownTabs => viewModel.plannerHasTabs,
        _ => true,
      },
      canPick: (item) => switch (item) {
        EditorMenuItem.webSearch ||
        EditorMenuItem.bookmarks ||
        EditorMenuItem.openAnother ||
        EditorMenuItem.showOther ||
        EditorMenuItem.swapSides ||
        EditorMenuItem.turnSides ||
        EditorMenuItem.closeSide ||
        EditorMenuItem.study ||
        EditorMenuItem.studyTimer ||
        EditorMenuItem.calculator ||
        EditorMenuItem.feedback ||
        EditorMenuItem.twoPages => true,
        EditorMenuItem.find =>
          canEdit && context.read<SearchRepository?>() != null,
        EditorMenuItem.recordings =>
          canEdit && viewModel.recordings.isNotEmpty && !viewModel.isRecording,
        EditorMenuItem.share => canEdit && !viewModel.isExporting,
        EditorMenuItem.goToPage ||
        EditorMenuItem.deletePage => canEdit && viewModel.pages.length > 1,
        _ => canEdit,
      },
      isOn: (item) => switch (item) {
        EditorMenuItem.twoPages => viewModel.twoPages,
        EditorMenuItem.readAloud => _reading != null,
        _ => null,
      },
      isStacked: shared?.isStacked ?? false,
      onPicked: (item) => _onMenuItem(item, viewModel),
    );
  }

  Future<void> _openStudy(EditorViewModel viewModel) async {
    await context.push(Routes.studyPath(viewModel.notebookId));
    // The language of the handwriting may have been picked there.
    if (mounted) await viewModel.reloadTextPreferences();
  }

  /// Does what [item] in one of the notebook's menus does.
  void _onMenuItem(EditorMenuItem item, EditorViewModel viewModel) =>
      switch (item) {
        EditorMenuItem.study => unawaited(_openStudy(viewModel)),
        EditorMenuItem.openAnother => SideBySide.maybeOf(
          context,
        )?.onOpenAnother?.call(),
        EditorMenuItem.showOther => _shared?.onShowOther?.call(),
        EditorMenuItem.swapSides => _shared?.onSwap(),
        EditorMenuItem.turnSides => _shared?.onTurn?.call(),
        EditorMenuItem.closeSide => _shared?.onClose(),
        EditorMenuItem.studyTimer => showStudyTimer(context),
        EditorMenuItem.webSearch => _toggleBrowser(),
        EditorMenuItem.bookmarks => _showBookmarks(viewModel),
        EditorMenuItem.versions => _openVersions(viewModel),
        EditorMenuItem.pages => _openPageOverview(),
        EditorMenuItem.twoPages => viewModel.setTwoPages(!viewModel.twoPages),
        EditorMenuItem.find => _openFind(),
        EditorMenuItem.readAloud => unawaited(_toggleReading(viewModel)),
        EditorMenuItem.calculator => _openCalculator(),
        EditorMenuItem.goToPage => unawaited(_goToPage(viewModel)),
        EditorMenuItem.addPage => _addPage(viewModel),
        EditorMenuItem.pageDesigns => _openPageDesigns(viewModel),
        EditorMenuItem.deletePage => _deletePage(viewModel),
        EditorMenuItem.paper => showPaperSheet(context, viewModel),
        EditorMenuItem.dayPages => _editDayPages(viewModel),
        EditorMenuItem.ownTabs => showOwnTabsSheet(context, viewModel),
        EditorMenuItem.takePhoto => _takePhoto(viewModel),
        EditorMenuItem.scanPages => _scanPages(viewModel),
        EditorMenuItem.insertImage => _insertImages(viewModel),
        EditorMenuItem.paste => _paste(viewModel),
        EditorMenuItem.stickers => _addSticker(viewModel),
        EditorMenuItem.table => unawaited(_addTable(viewModel)),
        EditorMenuItem.contents => unawaited(_makeContents(viewModel)),
        EditorMenuItem.note => unawaited(_addNote(viewModel)),
        EditorMenuItem.link => unawaited(_addLink(viewModel)),
        EditorMenuItem.recordings => _showRecordings(viewModel),
        EditorMenuItem.share => unawaited(_askAndShare(viewModel)),
        EditorMenuItem.feedback => unawaited(context.push(Routes.reportPath)),
      };

  /// Shows the page the user types the number of.
  Future<void> _goToPage(EditorViewModel viewModel) async {
    final index = await showGoToPage(
      context,
      pageCount: viewModel.pages.length,
    );
    if (index != null) _scroller.currentState?.showPage(index);
  }

  /// Does what the tool bar's [shortcut] does.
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
        ToolBarShortcut.readAloud => unawaited(_toggleReading(viewModel)),
        ToolBarShortcut.calculator => _openCalculator(),
        ToolBarShortcut.ruler => _toggleDrawingTool(RulerViewModel.new),
        ToolBarShortcut.protractor => _toggleDrawingTool(
          ProtractorViewModel.new,
        ),
        ToolBarShortcut.compass => _toggleDrawingTool(
          () => CompassViewModel(viewModel.rulerUnit),
        ),
        ToolBarShortcut.openAnother => SideBySide.maybeOf(
          context,
        )?.onOpenAnother?.call(),
        ToolBarShortcut.study => unawaited(_openStudy(viewModel)),
        ToolBarShortcut.note => unawaited(_addNote(viewModel)),
        ToolBarShortcut.table => unawaited(_addTable(viewModel)),
        ToolBarShortcut.link => unawaited(_addLink(viewModel)),
        ToolBarShortcut.pageDesigns => _openPageDesigns(viewModel),
      };

  /// What the tool bar [which] needs from here. The first one is at
  /// [usualPlace] until the user picks another.
  ToolBarActions _toolBarActions(
    EditorViewModel viewModel,
    WhichToolBar which, {
    required ToolBarPlace usualPlace,
    required bool isPhone,
  }) => ToolBarActions(
    run: (shortcut) => _runShortcut(shortcut, viewModel),
    isOn: (shortcut) => switch (shortcut) {
      ToolBarShortcut.ruler => _drawingTool is RulerViewModel,
      ToolBarShortcut.protractor => _drawingTool is ProtractorViewModel,
      ToolBarShortcut.compass => _drawingTool is CompassViewModel,
      ToolBarShortcut.zoomBox => _zoomBox != null,
      ToolBarShortcut.readAloud => _reading != null,
      _ => false,
    },
    addTools: () => showToolBarSheet(
      context,
      viewModel,
      which: which,
      usualPlace: usualPlace,
      wideBar: !isPhone,
      canAdd: (shortcut) => switch (shortcut) {
        ToolBarShortcut.readAloud => _canRead(context),
        ToolBarShortcut.find => context.read<SearchRepository?>() != null,
        ToolBarShortcut.openAnother => SideBySide.maybeOf(context) != null,
        _ => true,
      },
    ),
  );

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

  /// Asks what to share the notebook as, then offers it to other apps.
  Future<void> _askAndShare(EditorViewModel viewModel) async {
    final as = await askWhatToShare(context, hasPage: true);
    if (as == null || !mounted) return;
    await switch (as) {
      ShareAs.pdf => _exportPdf(viewModel),
      ShareAs.notebook => _share(
        viewModel.exportNotebook,
        mimeType: NotebookFile.mimeType,
        what: 'the notebook file',
      ),
      ShareAs.page => _sharePageImage(viewModel),
    };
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

  void _addPage(EditorViewModel viewModel, {bool last = false}) {
    final index = viewModel.addPage(last: last);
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

  /// Asks for what it takes to search handwriting too, then does.
  Future<void> _searchHandwriting(EditorViewModel viewModel) async {
    final canRead = await showHandwritingSheet(
      context,
      why: 'To search what you wrote by hand,',
    );
    if (canRead != true || !mounted) return;
    await viewModel.reloadTextPreferences();
    await _finder?.findAgain();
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
    if (_drawingTool?.wasTouchedLast ?? false) return;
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
    final usualPlace = screen == WindowSize.compact
        ? ToolBarPlace.bottom
        : ToolBarPlace.top;
    final places = viewModel.toolBars.places(usualPlace);
    List<WhichToolBar> barsAt(ToolBarPlace place) => [
      for (final MapEntry(key: which, value: at) in places.entries)
        if (at == place) which,
    ];
    ToolBarActions actionsOf(WhichToolBar which) => _toolBarActions(
      viewModel,
      which,
      usualPlace: usualPlace,
      isPhone: isPhone,
    );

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
                    (_drawingTool?.isHeld ?? false),
                pens: _pens,
                quickTouches: viewModel.quickTouches.used,
                onQuickTouch: (touch) => _onQuickTouch(touch, viewModel),
                onCurrentPageChanged: viewModel.setCurrentPage,
                coveredTop: _findBarHeight,
                // The page number's, which would hide a corner for good.
                cornerRoom: kMinInteractiveDimension,
                // A planner has a page for every day already.
                end: viewModel.isPlanner
                    ? null
                    : AddPageButton(
                        pens: _pens,
                        onPressed: () => _addPage(viewModel, last: true),
                      ),
                pageBuilder: (context, index) =>
                    _pageCanvas(viewModel, pages[index]),
                overlayBuilder: _zoomBox == null && _drawingTool == null
                    ? null
                    : (context, view, pageRect) => Stack(
                        children: [
                          if (_drawingTool case final tool?) ...[
                            Positioned.fill(
                              child: _drawingToolOverPages(
                                tool,
                                ToolSurroundings(
                                  view: view,
                                  pointSize: _pointSize(viewModel, pageRect),
                                  pens: _pens,
                                  fingersDraw: viewModel.drawWithFinger,
                                  isDrawnAlong: () => viewModel.isGuided,
                                  stopFinger: viewModel.cancelFinger,
                                  unit: viewModel.rulerUnit,
                                  onUnit: (unit) {
                                    if (tool is CompassViewModel) {
                                      tool.measureIn(unit);
                                    }
                                    viewModel.setRulerUnit(unit);
                                  },
                                  onCardOpen: (open) =>
                                      viewModel.setToolOptionsOpen(tool, open),
                                  onClose: _putDrawingToolAway,
                                ),
                              ),
                            ),
                            Positioned.fill(
                              child: DrawnAlongLabel(
                                drawn: viewModel.drawnAlong,
                                words: (drawn) =>
                                    drawn.measured.words(viewModel.rulerUnit),
                                pageRect: (page) =>
                                    pageRect(viewModel.pages.indexOf(page)),
                              ),
                            ),
                          ],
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
              top: 12,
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
            right: viewModel.plannerHasTabs ? null : 12,
            bottom: viewModel.plannerHasTabs ? 0 : null,
            left: viewModel.plannerHasTabs ? 4 : null,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // A phone's top bar has no room for it.
                if (isPhone && _shared?.side != NotebookSide.second)
                  const StudyTimerButton(onlyWhenActive: true, floating: true),
                GuideSpot(
                  EditorSpot.pageNumber,
                  child: PageNumber(
                    page: viewModel.currentPage + 1,
                    pageCount: pages.length,
                    actions: _menuActions(viewModel),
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
                    onReadHandwriting: () =>
                        unawaited(_searchHandwriting(viewModel)),
                    onClose: _closeFind,
                  ),
                ),
              ),
            ),
          for (final which in barsAt(ToolBarPlace.floating))
            Positioned.fill(
              child: FloatingToolBar(
                key: ValueKey(which),
                viewModel: viewModel,
                which: which,
                actions: actionsOf(which),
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
                          label: const Text('Bring the zoom window here'),
                          onPressed: () => _bringZoomBox(zoomBox, viewModel),
                        ),
                      ),
              ),
            ),
          if (showBrowser && browserFloats)
            Positioned.fill(child: _browserWindow()),
        ],
      );
      final onLeft = barsAt(ToolBarPlace.left);
      final onRight = barsAt(ToolBarPlace.right);
      Widget sideBars(List<WhichToolBar> bars, {required bool left}) =>
          _SideToolBars(
            viewModel: viewModel,
            onLeft: left,
            actions: {for (final which in bars) which: actionsOf(which)},
          );
      body = LayoutBuilder(
        builder: (context, constraints) {
          // Room for the pages and web search.
          final room =
              constraints.maxWidth -
              (onLeft.length + onRight.length) * toolBarThickness -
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
              if (onLeft.isNotEmpty) sideBars(onLeft, left: true),
              Expanded(
                child: SafeArea(
                  top: false,
                  left: onLeft.isEmpty,
                  right: onRight.isEmpty && !browserBeside,
                  child: overPages,
                ),
              ),
              if (onRight.isNotEmpty) sideBars(onRight, left: false),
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

    final backCloses =
        showBrowser ||
        _finder != null ||
        viewModel.pickingColor ||
        viewModel.hasSelection;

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
        // The phone's Back first closes what's open here: a tool's options,
        // a selection, the find bar. On web search beside or over the pages,
        // when it was touched last, it goes back; over them, it closes it in
        // the end.
        child: PopScope(
          canPop: !backCloses,
          onPopInvokedWithResult: (didPop, _) {
            // Or the notebook beside this one has something to close.
            if (didPop || !backCloses) return;
            final browser = context.read<BrowserViewModel>();
            if (ModalRoute.of(context)?.willHandlePopInternally ?? false) {
              Navigator.of(context).pop();
            } else if (showBrowser && _browserTouched && browser.canGoBack) {
              browser.goBack();
            } else if (showBrowser && _browserTouched && browserFloats) {
              _closeBrowser();
            } else if (viewModel.pickingColor) {
              viewModel.cancelPickingColor();
            } else if (viewModel.hasSelection) {
              viewModel.clearSelection();
            } else if (_finder != null) {
              _closeFind();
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
              barsAt,
              actionsOf,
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

  /// Reads the pages aloud from the one in view on, or stops. Handwriting that
  /// can't be read yet is asked about first.
  Future<void> _toggleReading(EditorViewModel viewModel) async {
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
    final texts = context.read<NotebookTextRepository>();
    await viewModel.saved;
    if (await texts.hasUnreadHandwriting(viewModel.notebookId)) {
      if (!mounted) return;
      final canRead = await showHandwritingSheet(
        context,
        why: 'Some of these notes are written by hand. To read them,',
        without: 'Leave them out',
      );
      if (canRead == null) return;
      await viewModel.reloadTextPreferences();
    }
    if (!mounted || _reading != null) return;
    final from = viewModel.currentPage;
    var at = from;
    final reading = ReadingViewModel(
      voice: context.read(),
      settings: context.read(),
      source: PagesReading(
        texts: texts,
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

  /// Lays a tool to draw along on the pages, in place of another one, or puts
  /// it away if it's there.
  void _toggleDrawingTool<T extends DrawingToolViewModel>(T Function() make) {
    final before = _drawingTool;
    setState(() => _drawingTool = before is T ? null : make());
    before?.dispose();
  }

  void _putDrawingToolAway() {
    final tool = _drawingTool;
    setState(() => _drawingTool = null);
    tool?.dispose();
  }

  static Widget _drawingToolOverPages(
    DrawingToolViewModel tool,
    ToolSurroundings around,
  ) => switch (tool) {
    RulerViewModel() => RulerOverPages(ruler: tool, around: around),
    ProtractorViewModel() => ProtractorOverPages(
      protractor: tool,
      around: around,
    ),
    CompassViewModel() => CompassOverPages(compass: tool, around: around),
    _ => const SizedBox.shrink(),
  };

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
        final tool = _drawingTool;
        // Fingers on it move it.
        if (tool?.holds(pointer.pointer) ?? false) return;
        tool?.wasTouchedLast = false;
        viewModel.pointerDown(page, pointer, along: _toolOn(page, viewModel));
      },
      onPointerMove: (pointer, at) {
        final (onPage, carried) = _follow(viewModel, page, pointer, at);
        if (carried case (final next, final onNext)) {
          viewModel.pointerCrossed(
            onPage,
            next,
            onNext,
            along: _toolOn(next, viewModel),
          );
        } else {
          viewModel.pointerMove(onPage);
        }
      },
      onPointerUp: (pointer, at) =>
          viewModel.pointerUp(_follow(viewModel, page, pointer, at).$1),
      onPointerCancel: viewModel.pointerCancel,
    ),
  );

  /// Where the ruler, or the tool in its place, lies on [page], if one is
  /// out.
  ToolOnPage? _toolOn(PageInk page, EditorViewModel viewModel) =>
      switch (_scroller.currentState?.pageRect(viewModel.pages.indexOf(page))) {
        final at? => _drawingTool?.on(at, page.width),
        null => null,
      };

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
    // The page the ink is on, which the ruler may keep from where the finger
    // or pen is.
    final drawn = viewModel.guided(onCurrent);
    final moved = Offset(drawn.x - onCurrent.x, drawn.y - onCurrent.y);
    final under = scroller.pointAt(at + moved / onCurrent.pixel);
    if (under == null || under.index >= pages.length) return (onCurrent, null);
    final next = pages[under.index];
    if (next == current) return (onCurrent, null);
    final onNext = scroller.pointOnPage(under.index, at) ?? under;
    return (onCurrent, (next, on(next, onNext)));
  }

  /// Leaves the notebook at once, whatever is open on it.
  void _leave() {
    final navigator = Navigator.of(context);
    // Each of these closes something, such as a tool's options.
    while (ModalRoute.of(context)?.willHandlePopInternally ?? false) {
      navigator.pop();
    }
    navigator.pop();
  }

  Widget _scaffold(
    BuildContext context,
    EditorViewModel viewModel,
    Widget body,
    bool canEdit,
    bool isPhone,
    List<WhichToolBar> Function(ToolBarPlace place) barsAt,
    ToolBarActions Function(WhichToolBar which) actionsOf,
    bool showBrowser,
  ) {
    final notebook = viewModel.notebook;
    // One above the other.
    Widget levelBars(List<WhichToolBar> bars) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final which in bars)
          SizedBox(
            height: toolBarThickness,
            child: Center(
              child: isPhone
                  ? CompactToolBar(
                      viewModel: viewModel,
                      which: which,
                      actions: actionsOf(which),
                    )
                  : WideToolBar(
                      viewModel: viewModel,
                      which: which,
                      actions: actionsOf(which),
                    ),
            ),
          ),
      ],
    );
    final above = canEdit ? barsAt(ToolBarPlace.top) : const <WhichToolBar>[];
    final shared = _shared;
    final roomForMore = _roomForMore(context, viewModel);
    final bookmarksInMenu = roomForMore < 1;
    final searchInMenu = roomForMore < 2;
    final name = notebook?.title ?? '';
    // A phone held upright has no room for it beside the buttons.
    final nameIsAbove = _topWidth(context) < 500;
    final bar = AppBar(
      primary: !nameIsAbove,
      // Back leaves both.
      leading: shared?.side == NotebookSide.second
          ? Center(
              child: NamedButton(
                label: 'Close this notebook',
                name: 'Close',
                icon: const Icon(LucideIcons.x),
                onPressed: shared?.onClose,
              ),
            )
          : (ModalRoute.of(context)?.impliesAppBarDismissal ?? false)
          ? Center(
              child: NamedButton(
                label: MaterialLocalizations.of(context).backButtonTooltip,
                icon: const BackButtonIcon(),
                onPressed: _leave,
              ),
            )
          : null,
      toolbarHeight: nameIsAbove ? kMinInteractiveDimension : null,
      scrolledUnderElevation: nameIsAbove ? 0 : null,
      title: nameIsAbove ? null : TitleName(name),
      actions: [
        if (!isPhone && shared?.side != NotebookSide.second)
          const StudyTimerButton(onlyWhenActive: true),
        GuideSpot(
          EditorSpot.top,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (canEdit && !searchInMenu)
                NamedButton(
                  label: showBrowser ? 'Close web search' : 'Web search',
                  name: 'Web',
                  picked: showBrowser,
                  icon: const Icon(LucideIcons.globe),
                  onPressed: _toggleBrowser,
                ),
              // On phones it's in the menu, and can go on the tool bar.
              if (!isPhone)
                if (SideBySide.maybeOf(context)?.onOpenAnother case final open?)
                  NamedButton(
                    label: ToolBarShortcut.openAnother.label,
                    name: ToolBarShortcut.openAnother.shortLabel,
                    icon: const Icon(LucideIcons.columns2),
                    onPressed: open,
                  ),
              if (canEdit && viewModel.isRecording) ...[
                viewModel.isRecordingPaused
                    ? NamedButton(
                        label: 'Resume recording',
                        name: 'Resume',
                        icon: const Icon(LucideIcons.mic),
                        onPressed: () => _resumeRecording(viewModel),
                      )
                    : NamedButton(
                        label: 'Pause recording',
                        name: 'Pause',
                        icon: const Icon(Icons.pause),
                        onPressed: () => _pauseRecording(viewModel),
                      ),
                NamedButton(
                  label: 'Stop recording',
                  name: 'Stop',
                  icon: Icon(
                    Icons.stop_circle,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  onPressed: () => _stopRecording(viewModel),
                ),
              ] else if (canEdit)
                NamedButton(
                  label: 'Record',
                  icon: const Icon(LucideIcons.mic),
                  onPressed: () => _startRecording(viewModel),
                ),
              if (!bookmarksInMenu)
                NamedButton(
                  label: 'Bookmarks',
                  name: 'Bookmark',
                  picked: viewModel.bookmarkOf(viewModel.currentPage) != null,
                  icon: const Icon(LucideIcons.bookmark),
                  pickedIcon: const Icon(LucideIcons.bookmarkCheck),
                  onPressed: () => _showBookmarks(viewModel),
                ),
              NamedButton(
                label: 'Undo',
                icon: const Icon(LucideIcons.undo2),
                onPressed: viewModel.canUndo ? viewModel.undo : null,
              ),
              NamedButton(
                label: 'Redo',
                icon: const Icon(LucideIcons.redo2),
                onPressed: viewModel.canRedo ? viewModel.redo : null,
              ),
              EditorMenu(
                actions: _menuActions(
                  viewModel,
                  canEdit: canEdit,
                  searchInMenu: searchInMenu,
                  bookmarksInMenu: bookmarksInMenu,
                ),
              ),
            ],
          ),
        ),
      ],
      bottom: above.isEmpty
          ? null
          : PreferredSize(
              preferredSize: Size.fromHeight(above.length * toolBarThickness),
              child: levelBars(above),
            ),
    );
    final topBar = nameIsAbove
        ? nameAboveBar(context, name: name, bar: bar)
        : bar;
    final toolsBelow = barsAt(ToolBarPlace.bottom);
    final zoomBox = canEdit ? _zoomBox : null;
    // Whatever is last keeps clear of the system's own bar.
    final below = [
      if (viewModel.isListening)
        MediaQuery.removePadding(
          context: context,
          removeBottom: toolsBelow.isNotEmpty || zoomBox != null,
          child: PlayerBar(viewModel: viewModel),
        ),
      if (toolsBelow.isNotEmpty)
        Material(
          color: Theme.of(context).colorScheme.surfaceContainer,
          child: SafeArea(
            top: false,
            bottom: zoomBox == null,
            child: levelBars(toolsBelow),
          ),
        ),
    ];
    final screen = Scaffold(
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
    return GuideScope(
      spots: _spots,
      child: IconNames(
        areShown: viewModel.iconNames,
        // For the top bar, with the longest name there can be in it, so that
        // recording doesn't change the others. Toolbars have their own.
        child: EvenNames(
          names: const ['Bookmark'],
          width: NamedButton.size,
          child: screen,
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
class _SideToolBars extends StatelessWidget {
  const _SideToolBars({
    required this.viewModel,
    required this.onLeft,
    required this.actions,
  });

  final EditorViewModel viewModel;
  final bool onLeft;

  /// What each of them needs, from left to right.
  final Map<WhichToolBar, ToolBarActions> actions;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        left: onLeft,
        right: !onLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          textDirection: TextDirection.ltr,
          children: [
            for (final MapEntry(key: which, value: actions) in actions.entries)
              SizedBox(
                width: toolBarThickness,
                child: Center(
                  child: CompactToolBar(
                    viewModel: viewModel,
                    which: which,
                    actions: actions,
                    axis: Axis.vertical,
                    optionsSide: onLeft
                        ? ToolOptionsSide.right
                        : ToolOptionsSide.left,
                  ),
                ),
              ),
          ],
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

import 'dart:async';
import 'dart:ui' as ui;

import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/scan.dart';
import '../../../routing/routes.dart';
import '../../core/edge_scroller.dart';
import '../../core/layout/window_size.dart';
import '../../core/page_look_choice.dart';
import '../../core/screen_title.dart';
import '../../notebooks/widgets/notebook_dialogs.dart';
import '../../straighten/widgets/straighten_screen.dart';
import '../view_models/scan_view_model.dart';

/// Photographs pages in one go. The pages show as they'll be in the
/// notebook: tap one to change it, hold and drag one to move it, or take one
/// out.
///
/// It closes with true once they can go in the notebook it was opened from,
/// and opens the new notebook otherwise.
class ScanScreen extends StatelessWidget {
  const ScanScreen({super.key});

  /// Below this height, such as on a phone on its side, the looks go to the
  /// top to make room for the pages.
  static const _shortHeight = 480.0;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ScanViewModel>();
    final pages = viewModel.pages;
    final isShort = MediaQuery.sizeOf(context).height < _shortHeight;
    final onLookPicked = viewModel.isFinishing ? null : viewModel.setLook;
    return PopScope(
      canPop: pages.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_leave(context));
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(LucideIcons.x),
            onPressed: () => Navigator.maybePop(context),
          ),
          title: ScreenTitle(
            pages.isEmpty ? 'Scan pages' : _count(pages.length),
          ),
          actions: [
            if (isShort && pages.isNotEmpty)
              PageLookMenu(look: viewModel.look, onPicked: onLookPicked),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          top: false,
          child: viewModel.isLoading || pages.isEmpty && viewModel.isTaking
              ? const Center(child: CircularProgressIndicator())
              : pages.isEmpty
              ? _Start(viewModel: viewModel)
              : Column(
                  children: [
                    if (!isShort) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(0, 8, 0, 4),
                        child: PageLookChoice(
                          look: viewModel.look,
                          onPicked: onLookPicked,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          pages.length == 1
                              ? 'Tap the page to change it.'
                              : 'Tap a page to change it. Hold one and drag it '
                                    'to move it.',
                          style: Theme.of(context).textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                    Expanded(child: _Pages(viewModel: viewModel)),
                  ],
                ),
        ),
        // Messages show above it, so they never cover its buttons.
        bottomNavigationBar: pages.isEmpty
            ? null
            : SafeArea(top: false, child: _Actions(viewModel: viewModel)),
      ),
    );
  }

  /// Closes the screen, after asking if there are photos to lose.
  static Future<void> _leave(BuildContext context) async {
    final viewModel = context.read<ScanViewModel>();
    if (viewModel.isFinishing) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final one = viewModel.pages.length == 1;
    final throwAway = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(one ? 'Throw the page away?' : 'Throw the pages away?'),
        content: Text(
          one
              ? "It isn't in a notebook yet. Its photo will be deleted from "
                    'the app.'
              : "They aren't in a notebook yet. Their photos will be deleted "
                    'from the app.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Throw away'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(one ? 'Keep it' : 'Keep them'),
          ),
        ],
      ),
    );
    if (throwAway != true || !context.mounted) return;
    // With its button to put a page back.
    messenger.clearSnackBars();
    await viewModel.throwAway();
    navigator.pop();
  }
}

String _count(int pages) => pages == 1 ? '1 page' : '$pages pages';

/// Opens the camera, and says so if that doesn't work.
Future<void> _takePhotos(BuildContext context, ScanViewModel viewModel) async {
  final messenger = ScaffoldMessenger.of(context);
  if (!await viewModel.takePhotos()) {
    _tell(messenger, "Couldn't take the photos.");
  } else if (viewModel.isFull) {
    _tellFull(messenger);
  }
}

Future<void> _choosePictures(
  BuildContext context,
  ScanViewModel viewModel,
) async {
  final messenger = ScaffoldMessenger.of(context);
  if (!await viewModel.choosePictures()) {
    _tell(messenger, "Couldn't get the pictures.");
  } else if (viewModel.isFull) {
    _tellFull(messenger);
  }
}

void _tellFull(ScaffoldMessengerState messenger) => _tell(
  messenger,
  "That's ${Scan.mostPages} pages, the most in one go. Add them first, then "
  'scan more.',
);

void _tell(
  ScaffoldMessengerState messenger,
  String message, {
  SnackBarAction? action,
}) => messenger
  ..clearSnackBars()
  ..showSnackBar(SnackBar(content: Text(message), action: action));

/// Says how it works, before there are pages.
class _Start extends StatelessWidget {
  const _Start({required this.viewModel});

  final ScanViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isShort = MediaQuery.sizeOf(context).height < ScanScreen._shortHeight;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: 24,
          vertical: isShort ? 8 : 24,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isShort ? 640 : 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!isShort) ...[
                Icon(
                  LucideIcons.scanText,
                  size: 56,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 16),
              ],
              Text(
                'Turn paper into pages',
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'Take a photo of each page, one after another: the camera '
                'opens again by itself. When you have them all, go back.\n\n'
                'Each photo becomes a page you can write on, cut out and '
                'made white like a scan.',
                textAlign: TextAlign.center,
              ),
              SizedBox(height: isShort ? 12 : 24),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: viewModel.isTaking
                        ? null
                        : () => _takePhotos(context, viewModel),
                    icon: const Icon(LucideIcons.camera),
                    label: const Text('Take photos'),
                  ),
                  OutlinedButton.icon(
                    onPressed: viewModel.isTaking
                        ? null
                        : () => _choosePictures(context, viewModel),
                    icon: const Icon(LucideIcons.images),
                    label: const Text('Choose pictures'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The pages, small, in their order.
class _Pages extends StatelessWidget {
  const _Pages({required this.viewModel});

  final ScanViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final pages = viewModel.pages;
    final isPhone = WindowSize.of(context) == WindowSize.compact;
    return GridView.builder(
      padding: EdgeInsets.all(isPhone ? 12 : 24),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        // Two in a row on a phone, big enough to see whether they came out.
        maxCrossAxisExtent: isPhone ? 216 : 240,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.68,
      ),
      itemCount: pages.length,
      itemBuilder: (context, index) => _PageTile(
        key: ValueKey(pages[index].id),
        viewModel: viewModel,
        page: pages[index],
        index: index,
      ),
    );
  }
}

/// A page, with a button to remove it. Tapping it changes it, and holding it
/// drags it to another place.
class _PageTile extends StatefulWidget {
  const _PageTile({
    super.key,
    required this.viewModel,
    required this.page,
    required this.index,
  });

  final ScanViewModel viewModel;
  final ScannedPage page;
  final int index;

  @override
  State<_PageTile> createState() => _PageTileState();
}

class _PageTileState extends State<_PageTile>
    with AutomaticKeepAliveClientMixin, SingleTickerProviderStateMixin {
  late final _scroller = EdgeScroller(this);
  bool _isDragged = false;

  /// The picture shown, which is the one before while the next is made, and
  /// its ID.
  ui.Image? _image;
  String? _shown;
  String? _loading;

  // Kept while it's dragged, though the list scrolls away from it: it hears
  // where the finger is.
  @override
  bool get wantKeepAlive => _isDragged;

  ScanViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(_PageTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    unawaited(_load());
  }

  @override
  void dispose() {
    _scroller.dispose();
    _image?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final id = widget.page.pictureId;
    // What follows the finger is drawn with the picture it has.
    if (id == null || id == _shown || id == _loading || _isDragged) return;
    _loading = id;
    ui.Image? image;
    try {
      image = await _viewModel.loadPicture(id);
    } catch (error, stackTrace) {
      // It may have been made anew at that moment.
      if (mounted && widget.page.pictureId == id) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'scan',
          ),
        );
      }
    }
    if (_loading == id) _loading = null;
    if (image == null) return;
    if (!mounted || widget.page.pictureId != id || _isDragged) {
      return image.dispose();
    }
    setState(() {
      _image?.dispose();
      _image = image;
      _shown = id;
    });
  }

  void _setDragged(bool isDragged) {
    _isDragged = isDragged;
    if (isDragged) {
      updateKeepAlive();
      return;
    }
    _scroller.stop();
    if (!mounted) return;
    updateKeepAlive();
    unawaited(_load());
  }

  /// Takes the page at [from] here, unless the list scrolled this away from
  /// under a still [finger].
  void _drop(int from, Offset finger) {
    final box = context.findRenderObject()! as RenderBox;
    if ((Offset.zero & box.size).contains(box.globalToLocal(finger))) {
      unawaited(_viewModel.move(from, widget.index));
    }
  }

  Future<void> _change() async {
    // One that a page was removed would cover what's there.
    ScaffoldMessenger.of(context).clearSnackBars();
    final page = widget.page;
    final picked = await pickPageOnPhoto(
      context,
      title: 'Page ${widget.index + 1}',
      loadPhoto: () => _viewModel.loadPhoto(page),
      corners: page.corners,
      turns: page.turns,
      look: page.look,
    );
    if (picked == null) return;
    await _viewModel.pick(
      page,
      corners: picked.corners,
      turns: picked.turns,
      look: picked.look,
    );
  }

  Future<void> _remove() async {
    final messenger = ScaffoldMessenger.of(context);
    final (viewModel, page, index) = (_viewModel, widget.page, widget.index);
    await viewModel.remove(page);
    _tell(
      messenger,
      'Page ${index + 1} removed.',
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => unawaited(viewModel.putBack(page, index)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colors = Theme.of(context).colorScheme;
    final index = widget.index;
    final number = index + 1;
    final isUnreadable = _viewModel.isUnreadable(widget.page);
    final canChange = !_viewModel.isFinishing;
    final image = _image;
    final picture = AspectRatio(
      aspectRatio: image == null ? 0.72 : image.width / image.height,
      child: ColoredBox(
        color: colors.surfaceContainerHighest,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RawImage(
              image: image,
              fit: BoxFit.fill,
              filterQuality: FilterQuality.medium,
            ),
            if (isUnreadable)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Center(
                  child: Text(
                    "This photo can't be read.",
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else if (_viewModel.isBeingMade(widget.page))
              const Center(
                child: SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 3),
                ),
              ),
          ],
        ),
      ),
    );
    Widget tile({bool dropHere = false}) => Column(
      children: [
        Expanded(
          child: Align(
            // Right above its number, also when it's wide and low.
            alignment: Alignment.bottomCenter,
            child: Stack(
              children: [
                Padding(
                  // Room for the button in the corner.
                  padding: const EdgeInsets.only(top: 12, right: 12),
                  child: Semantics(
                    button: true,
                    label: isUnreadable
                        ? "Page $number. This photo can't be read."
                        : 'Page $number',
                    excludeSemantics: true,
                    onTap: canChange && !isUnreadable ? _change : null,
                    child: InkWell(
                      onTap: canChange && !isUnreadable ? _change : null,
                      child: DecoratedBox(
                        position: DecorationPosition.foreground,
                        decoration: BoxDecoration(
                          border: Border.all(
                            width: dropHere ? 3 : 1,
                            color: dropHere
                                ? colors.primary
                                : colors.outlineVariant,
                          ),
                        ),
                        child: picture,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: IconButton.filledTonal(
                    tooltip: 'Remove page $number',
                    visualDensity: VisualDensity.compact,
                    iconSize: 18,
                    icon: const Icon(LucideIcons.x),
                    onPressed: canChange ? _remove : null,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Text(
              '$number',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ),
      ],
    );
    if (!canChange || _viewModel.pages.length < 2) return tile();
    return DragTarget<int>(
      onWillAcceptWithDetails: (details) => details.data != index,
      onAcceptWithDetails: (details) => _drop(details.data, details.offset),
      builder: (context, candidates, rejected) => LongPressDraggable<int>(
        data: index,
        maxSimultaneousDrags: 1,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        onDragStarted: () => _setDragged(true),
        onDragUpdate: (details) =>
            _scroller.follow(details.globalPosition, Scrollable.of(context)),
        // One of these always comes, also when the page is gone by then.
        onDragCompleted: () => _setDragged(false),
        onDraggableCanceled: (_, _) => _setDragged(false),
        feedback: FractionalTranslation(
          translation: const Offset(-0.5, -0.5),
          child: Opacity(
            opacity: 0.85,
            child: Material(
              elevation: 4,
              child: SizedBox(width: 110, child: picture),
            ),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.3, child: tile()),
        child: tile(dropHere: candidates.isNotEmpty),
      ),
    );
  }
}

/// More photos, and what to do with the pages.
class _Actions extends StatelessWidget {
  const _Actions({required this.viewModel});

  final ScanViewModel viewModel;

  Future<void> _finish(BuildContext context) async {
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final isNew = viewModel.isNewNotebook;
    var name = '';
    if (isNew) {
      final today = MaterialLocalizations.of(context)
          .formatShortMonthDay(DateTime.now());
      final typed = await showNotebookNameDialog(
        context,
        title: 'New notebook',
        confirmLabel: 'Create',
        initialName: 'Scan, $today',
      );
      if (typed == null || !context.mounted) return;
      name = typed;
    }
    // With its button to put a page back.
    messenger.clearSnackBars();
    final before = viewModel.goodPages;
    final notebookId = await viewModel.finish(name: name);
    if (!context.mounted) return;
    if (notebookId == null) {
      _tell(messenger, switch (before - viewModel.goodPages) {
        0 => "Couldn't make the pages. Try again.",
        1 => "A photo can't be read. Take it again, or go on without it.",
        final many =>
          "$many photos can't be read. Take them again, or go on without them.",
      });
    } else if (isNew) {
      router.go(Routes.notebook(notebookId));
    } else {
      // Not asked about: the notebook takes them now.
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = viewModel.isTaking || viewModel.isFinishing;
    final count = viewModel.goodPages;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Row(
        children: [
          IconButton.outlined(
            tooltip: 'Take more photos',
            icon: const Icon(LucideIcons.camera),
            onPressed: busy || viewModel.isFull
                ? null
                : () => _takePhotos(context, viewModel),
          ),
          IconButton.outlined(
            tooltip: 'Choose pictures',
            icon: const Icon(LucideIcons.images),
            onPressed: busy || viewModel.isFull
                ? null
                : () => _choosePictures(context, viewModel),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton(
              onPressed: busy || count == 0 ? null : () => _finish(context),
              child: Text(
                viewModel.isFinishing
                    ? '${viewModel.readyPages} of $count ready…'
                    : viewModel.isNewNotebook
                    ? 'Make a notebook'
                    : 'Add ${_count(count)}',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

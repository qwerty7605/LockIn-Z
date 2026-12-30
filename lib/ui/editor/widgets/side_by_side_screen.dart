import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/side_by_side.dart';
import '../../../routing/routes.dart';
import '../../core/layout/window_size.dart';
import '../../core/try_or_tell.dart';
import '../../notebooks/widgets/notebook_picker.dart';
import '../view_models/side_by_side_view_model.dart';
import 'pen_watch.dart';
import 'side_by_side.dart';

/// The open notebook, or two that share the screen, such as a PDF to read
/// and the user's notes on it: side by side or one above the other, with a
/// line between them to drag. Each is a whole editor, which stays where it
/// was as the other one opens and closes.
class SideBySideScreen extends StatefulWidget {
  const SideBySideScreen({
    super.key,
    required this.notebooks,
    required this.editor,
  });

  /// The IDs of the one or two notebooks, the left or upper one first.
  final List<String> notebooks;

  /// Builds the editor of a notebook, with all it works with.
  final Widget Function(String notebookId) editor;

  @override
  State<SideBySideScreen> createState() => _SideBySideScreenState();
}

class _SideBySideScreenState extends State<SideBySideScreen> {
  /// Keep the editors as they are when they move.
  final _keys = <String, GlobalKey>{};

  final _pens = PenWatch();

  @override
  void initState() {
    super.initState();
    context.read<SideBySideViewModel>().use(widget.notebooks.last);
  }

  @override
  void didUpdateWidget(SideBySideScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final open = widget.notebooks;
    // A notebook that opens again later is a new editor.
    _keys.removeWhere((id, _) => !open.contains(id));
    final viewModel = context.read<SideBySideViewModel>();
    final opened = open.where((id) => !oldWidget.notebooks.contains(id));
    if (opened.isNotEmpty || !open.contains(viewModel.inUse)) {
      viewModel.use(opened.lastOrNull ?? open.last);
    }
  }

  @override
  void dispose() {
    _pens.dispose();
    super.dispose();
  }

  /// Shows [notebooks]. The app's place says which are open, so whatever
  /// brings the user back here opens the same ones.
  void _show(List<String> notebooks) => context.go(
    Routes.notebook(notebooks.first, beside: notebooks.elementAtOrNull(1)),
  );

  void _close(String id) => _show([
    for (final other in widget.notebooks)
      if (other != id) other,
  ]);

  /// Lets the user pick a notebook to open beside the one that's open.
  Future<void> _openAnother() async {
    final viewModel = context.read<SideBySideViewModel>();
    final open = widget.notebooks.first;
    final others = await tryOrTell(
      context,
      () => viewModel.othersThan(open),
      "Couldn't find your notebooks.",
    );
    if (others == null || !mounted) return;
    final picked = await pickNotebookOrNew(
      context,
      title: 'Open another notebook',
      newOne: 'To take notes beside this one',
      notebooks: others.notebooks,
      library: others.library,
    );
    if (picked == null || !mounted) return;
    final other =
        picked.notebook ??
        await tryOrTell(
          context,
          () => viewModel.createNotesFor(open),
          "Couldn't make the notebook.",
        );
    if (other == null || !mounted || widget.notebooks.length > 1) return;
    _show([open, other.id]);
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<SideBySideViewModel>();
    final media = MediaQuery.of(context);
    final screen = WindowSize.fromWidth(media.size.width);
    Widget editor(String id) => KeyedSubtree(
      key: _keys.putIfAbsent(id, GlobalKey.new),
      child: widget.editor(id),
    );
    final [first, ...rest] = widget.notebooks;
    if (rest.isEmpty) {
      return SideBySide(
        screen: screen,
        pens: _pens,
        onOpenAnother: _openAnother,
        child: editor(first),
      );
    }
    // Loading takes a moment at most, and they'd jump to their places then.
    if (!viewModel.isLoaded) return const Scaffold();
    final second = rest.first;

    // What's typed in a dialog over them has its own room.
    final typing = ModalRoute.isCurrentOf(context) ?? true;
    final keyboard = typing ? media.viewInsets.bottom : 0.0;
    final system = media.viewPadding.copyWith(
      bottom: keyboard > 0 ? 0 : media.viewPadding.bottom,
    );
    final size = Size(
      media.size.width,
      math.max(0, media.size.height - keyboard),
    );
    final room = system.deflateSize(size);
    final places = SideBySidePlaces.on(
      room,
      viewModel.settings,
      typing: keyboard > 0,
    );
    final whole = Offset.zero & size;
    final (firstPlace, line, secondPlace) = switch (places) {
      null => (whole, Rect.zero, whole),
      SideBySidePlaces(isStacked: true, first: final height) => () {
        final top = system.top + height;
        final bottom = top + SideBySidePlaces.line;
        return (
          Rect.fromLTRB(0, 0, size.width, top),
          Rect.fromLTRB(0, top, size.width, bottom),
          Rect.fromLTRB(0, bottom, size.width, size.height),
        );
      }(),
      SideBySidePlaces(first: final width) => () {
        final left = system.left + width;
        final right = left + SideBySidePlaces.line;
        return (
          Rect.fromLTRB(0, 0, left, size.height),
          Rect.fromLTRB(left, 0, right, size.height),
          Rect.fromLTRB(right, 0, size.width, size.height),
        );
      }(),
    };
    final pushedOut = switch ((places, viewModel.lineAt)) {
      (final places?, final share?) => places.pushedOut(share),
      _ => null,
    };

    Widget half(NotebookSide side) {
      final isFirst = side == NotebookSide.first;
      final id = isFirst ? first : second;
      final place = isFirst ? firstPlace : secondPlace;
      final isShown = places != null || viewModel.inUse == id;
      // The edges it doesn't reach are the other one's.
      final padding = switch (places) {
        null => system,
        SideBySidePlaces(isStacked: true) => system.copyWith(
          top: isFirst ? null : 0,
          bottom: isFirst ? 0 : null,
        ),
        _ => system.copyWith(
          left: isFirst ? null : 0,
          right: isFirst ? 0 : null,
        ),
      };
      return Positioned.fromRect(
        key: ValueKey(id),
        rect: place,
        child: Offstage(
          offstage: !isShown,
          child: TickerMode(
            enabled: isShown,
            child: MediaQuery(
              data: media.copyWith(
                size: place.size,
                padding: padding,
                viewPadding: padding,
                viewInsets: EdgeInsets.zero,
              ),
              child: Semantics(
                container: true,
                // Drawn apart, so the app needn't go through the other's
                // ink when something changes in one.
                child: RepaintBoundary(
                  child: ClipRect(
                    child: Listener(
                      onPointerDown: (_) => viewModel.use(id),
                      // Its messages show on it, not on both.
                      child: ScaffoldMessenger(
                        child: SideBySide(
                          screen: screen,
                          pens: _pens,
                          shared: SharedScreen(
                            side: side,
                            isHidden: !isShown,
                            isStacked: places?.isStacked ?? false,
                            onSwap: () => _show([second, first]),
                            onClose: () => _close(id),
                            onTurn: places == null || !places.canTurn
                                ? null
                                : () => viewModel.setStacked(
                                    !places.isStacked,
                                    room: room,
                                  ),
                            onShowOther: places != null
                                ? null
                                : () =>
                                      viewModel.show(isFirst ? second : first),
                          ),
                          child: editor(id),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          half(NotebookSide.first),
          half(NotebookSide.second),
          if (places != null) ...[
            if (pushedOut != null)
              Positioned.fromRect(
                key: const ValueKey('pushed out'),
                rect: pushedOut == NotebookSide.first
                    ? firstPlace
                    : secondPlace,
                child: const _PushedOut(),
              ),
            // With a key, so a drag goes on when something comes before it.
            Positioned.fromRect(
              key: const ValueKey('line'),
              rect: line.inflate(_LineHandle.margin),
              child: _LineHandle(
                places: places,
                viewModel: viewModel,
                pens: _pens,
                onPushedOut: (side) =>
                    _close(side == NotebookSide.first ? first : second),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Covers a notebook that closes if the line is let go where it is.
class _PushedOut extends StatelessWidget {
  const _PushedOut();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colors.surface.withValues(alpha: 0.85),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Let go to close',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ),
    );
  }
}

/// The line between two notebooks. Dragging it gives one of them more room,
/// or closes the other if it's pushed to the end; a double tap gives both the
/// same.
class _LineHandle extends StatelessWidget {
  const _LineHandle({
    required this.places,
    required this.viewModel,
    required this.pens,
    required this.onPushedOut,
  });

  final SideBySidePlaces places;
  final SideBySideViewModel viewModel;
  final PenWatch pens;
  final ValueChanged<NotebookSide> onPushedOut;

  /// How far around the line touches still take it.
  static const margin = 4.0;

  double get _share => viewModel.lineAt ?? places.first / places.length;

  void _start(DragStartDetails details) => viewModel.dragLine(_share);

  void _drag(DragUpdateDetails details) {
    // The hand that writes rests on it.
    if (pens.isDown || viewModel.lineAt == null) return;
    viewModel.dragLine(_share + (details.primaryDelta ?? 0) / places.length);
  }

  void _end(DragEndDetails details) {
    final side = places.pushedOut(_share);
    viewModel.letLineGo(keep: side == null);
    if (side != null) onPushedOut(side);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final stacked = places.isStacked;
    final share = (_share * 100).round();
    return MouseRegion(
      cursor: stacked
          ? SystemMouseCursors.resizeRow
          : SystemMouseCursors.resizeColumn,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragStart: stacked ? null : _start,
        onHorizontalDragUpdate: stacked ? null : _drag,
        onHorizontalDragEnd: stacked ? null : _end,
        onHorizontalDragCancel: stacked ? null : viewModel.letLineGo,
        onVerticalDragStart: stacked ? _start : null,
        onVerticalDragUpdate: stacked ? _drag : null,
        onVerticalDragEnd: stacked ? _end : null,
        onVerticalDragCancel: stacked ? viewModel.letLineGo : null,
        onDoubleTap: viewModel.evenOut,
        child: Semantics(
          label: 'Room for the first notebook',
          value: '$share%',
          increasedValue: '${math.min(share + 10, 100)}%',
          decreasedValue: '${math.max(share - 10, 0)}%',
          onIncrease: () => _step(0.1),
          onDecrease: () => _step(-0.1),
          child: Padding(
            padding: const EdgeInsets.all(margin),
            child: ColoredBox(
              color: colors.surfaceContainer,
              child: Center(
                child: SizedBox(
                  width: stacked ? 40 : 4,
                  height: stacked ? 4 : 40,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.outline,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _step(double by) {
    viewModel
      ..dragLine(_share + by)
      ..letLineGo();
  }
}

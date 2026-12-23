import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/library.dart';
import '../../../domain/models/notebook.dart';
import '../view_models/notebook_list_view_model.dart';
import 'folder_widgets.dart';
import 'notebook_card.dart';

/// What's dragged over the home screen: the notebooks and folders picked,
/// all of them together.
class PickedCards {
  const PickedCards();
}

/// Lets a card be held, then dragged with the others picked onto a
/// [DropPlace]. The list scrolls while the finger is near its top or
/// bottom, as the folder may be out of view.
class HoldToDrag extends StatefulWidget {
  const HoldToDrag({
    super.key,
    required this.onHeld,
    required this.onDragging,
    required this.pile,
    required this.child,
  });

  /// Picks the card, if it isn't picked yet.
  final VoidCallback onHeld;

  /// Told true when dragging starts, and false when it ends.
  final ValueChanged<bool> onDragging;

  /// What follows the finger.
  final Widget pile;
  final Widget child;

  @override
  State<HoldToDrag> createState() => _HoldToDragState();
}

class _HoldToDragState extends State<HoldToDrag>
    with AutomaticKeepAliveClientMixin, SingleTickerProviderStateMixin {
  /// How near the list's top or bottom the finger scrolls it.
  static const _edge = 88.0;

  /// How fast it scrolls with the finger at the edge or past it, a second.
  static const _fastest = 1100.0;

  bool _dragging = false;
  Ticker? _ticker;
  Duration _scrolledAt = Duration.zero;

  /// How far the list scrolls a second: up when it's less than 0.
  double _speed = 0;

  // Kept while it's dragged, though the list scrolls away from it: it hears
  // where the finger is.
  @override
  bool get wantKeepAlive => _dragging;

  void _start() {
    _dragging = true;
    updateKeepAlive();
    widget.onHeld();
    widget.onDragging(true);
  }

  void _move(DragUpdateDetails details) {
    final list = Scrollable.of(context).context.findRenderObject();
    if (list is! RenderBox || !list.hasSize) return;
    final height = list.size.height;
    final edge = math.min(_edge, height / 4);
    final y = list.globalToLocal(details.globalPosition).dy;
    // Faster the nearer it is.
    final near = y < edge
        ? (y - edge) / edge
        : y > height - edge
        ? (y - height + edge) / edge
        : 0.0;
    _speed = near.clamp(-1, 1) * _fastest;
    if (_speed == 0) {
      _ticker?.stop();
    } else if (!(_ticker ??= createTicker(_scroll)).isActive) {
      _scrolledAt = Duration.zero;
      _ticker!.start();
    }
  }

  void _scroll(Duration elapsed) {
    final passed = elapsed - _scrolledAt;
    _scrolledAt = elapsed;
    final position = Scrollable.of(context).position;
    final to =
        (position.pixels +
                _speed * passed.inMicroseconds / Duration.microsecondsPerSecond)
            .clamp(position.minScrollExtent, position.maxScrollExtent);
    if (to != position.pixels) position.jumpTo(to);
  }

  void _end() {
    _dragging = false;
    _ticker?.stop();
    if (mounted) updateKeepAlive();
    widget.onDragging(false);
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return LongPressDraggable<PickedCards>(
      data: const PickedCards(),
      maxSimultaneousDrags: 1,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      onDragStarted: _start,
      onDragUpdate: _move,
      // One of these always comes, also when the card is gone by then.
      onDragCompleted: _end,
      onDraggableCanceled: (_, _) => _end(),
      feedback: widget.pile,
      child: Semantics(onLongPress: widget.onHeld, child: widget.child),
    );
  }
}

/// Where dragged cards can be let go, such as a folder. [builder] is told
/// whether they're over it.
class DropPlace extends StatelessWidget {
  const DropPlace({
    super.key,
    required this.onDrop,
    required this.builder,
    this.takes = true,
  });

  final VoidCallback onDrop;

  /// Whether the cards can go here: a folder doesn't go in itself.
  final bool takes;
  final Widget Function(BuildContext context, bool isOver) builder;

  @override
  Widget build(BuildContext context) => DragTarget<PickedCards>(
    onWillAcceptWithDetails: (_) {
      if (takes) HapticFeedback.selectionClick();
      return takes;
    },
    onAcceptWithDetails: (details) {
      // The list may have scrolled it away from under a still finger.
      final box = context.findRenderObject()! as RenderBox;
      final isOver = (Offset.zero & box.size).contains(
        box.globalToLocal(details.offset),
      );
      if (takes && isOver) onDrop();
    },
    builder: (context, over, _) => builder(context, takes && over.isNotEmpty),
  );
}

/// What follows the finger while cards are dragged: the one held, on a pile
/// if more are picked, with how many there are.
class DragPile extends StatelessWidget {
  const DragPile({
    super.key,
    required this.viewModel,
    this.folder,
    this.notebook,
  });

  /// Given to it, as it's drawn over the screen that provides it.
  final NotebookListViewModel viewModel;

  /// The card held.
  final Folder? folder;
  final Notebook? notebook;

  static const _size = Size(84, 108);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) {
      final colors = Theme.of(context).colorScheme;
      final count = viewModel.selectedCount;
      Widget card(double turn, Widget? child) => Transform.rotate(
        angle: turn,
        child: SizedBox.fromSize(
          size: _size,
          child: Material(
            elevation: 6,
            color: colors.surfaceContainerHigh,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: const BorderRadius.all(Radius.circular(14)),
              side: BorderSide(color: colors.outlineVariant),
            ),
            child: child,
          ),
        ),
      );
      return FractionalTranslation(
        // Above the finger, so what's under it shows.
        translation: const Offset(-0.5, -0.9),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (count > 2) card(0.16, null),
              if (count > 1) card(-0.1, null),
              card(0, _front(context)),
              if (count > 1)
                Positioned(
                  top: -10,
                  right: -10,
                  child: Badge.count(
                    count: count,
                    backgroundColor: colors.primary,
                    textColor: colors.onPrimary,
                    largeSize: 26,
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget _front(BuildContext context) {
    if (notebook case final notebook?) {
      final look = viewModel.library.coverOf(notebook.id);
      return FittedBox(
        fit: BoxFit.cover,
        child: SizedBox.fromSize(
          size: _size * 1.6,
          child: NotebookCover(
            notebook: notebook,
            look: look,
            picturePath: switch (look.pictureId) {
              final id? => viewModel.coverPath(id),
              null => null,
            },
          ),
        ),
      );
    }
    final color = Color(folder?.shownColor ?? Folder.colors.first);
    return ColoredBox(
      color: FolderCard.fill(context, color),
      child: Icon(
        LucideIcons.folder,
        size: 40,
        color: FolderCard.iconColor(context, color),
      ),
    );
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/quick_touches.dart';
import '../view_models/editor_view_model.dart';
import '../view_models/zoom_box_view_model.dart';
import 'page_canvas.dart';
import 'pen_watch.dart';
import 'quick_touch_detector.dart';
import 'shown_page.dart';
import 'zoom_box_sheet.dart';

/// A box along the bottom that shows a small part of the page bigger, to
/// write in: what's written there comes out small on the page. Dragging the
/// buttons above it makes it higher or lower.
///
/// Whatever draws on the pages draws in it. Two fingers move what it shows,
/// or one where fingers don't draw, and spreading them makes it bigger.
class ZoomBox extends StatelessWidget {
  const ZoomBox({
    super.key,
    required this.zoomBox,
    required this.editor,
    required this.room,
    required this.pens,
    required this.onQuickTouch,
    required this.onClose,
  });

  final ZoomBoxViewModel zoomBox;
  final EditorViewModel editor;

  /// How high the pages and the box are together, with what the system has
  /// under them.
  final double room;

  /// Where pens are, on the pages as well.
  final PenWatch pens;
  final ValueChanged<QuickTouch> onQuickTouch;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final room = this.room - MediaQuery.paddingOf(context).bottom;
    if (room < ZoomBoxViewModel.least) {
      // A window too low to write in.
      return Material(
        color: colors.surfaceContainer,
        child: const SafeArea(top: false, child: SizedBox.shrink()),
      );
    }
    return ListenableBuilder(
      listenable: zoomBox,
      builder: (context, _) => Material(
        color: colors.surfaceContainer,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: zoomBox.heightIn(room),
            child: Column(
              children: [
                _ZoomBar(zoomBox: zoomBox, room: room, onClose: onClose),
                Expanded(
                  child: _WritingArea(
                    zoomBox: zoomBox,
                    editor: editor,
                    pens: pens,
                    onQuickTouch: onQuickTouch,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The buttons above the box: to go along the line and to the next one,
/// make what it shows bigger or smaller, its settings, and closing it.
class _ZoomBar extends StatelessWidget {
  const _ZoomBar({
    required this.zoomBox,
    required this.room,
    required this.onClose,
  });

  final ZoomBoxViewModel zoomBox;
  final double room;
  final VoidCallback onClose;

  static const _buttons = 7;

  /// Makes the box higher by [pixels]. From its height now, not when last
  /// laid out, as a finger moves more often than the screen is drawn.
  void _grow(double pixels) =>
      zoomBox.setHeight(zoomBox.heightIn(room) + pixels, room: room);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    void step(double pixels) {
      _grow(pixels);
      zoomBox.save();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(
          kMinInteractiveDimension,
          constraints.maxWidth / _buttons,
        );
        Widget button(IconData icon, String name, VoidCallback? onPressed) =>
            SizedBox(
              width: width,
              height: kMinInteractiveDimension,
              child: IconButton(
                tooltip: name,
                icon: Icon(icon),
                onPressed: onPressed,
              ),
            );
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragUpdate: (details) => _grow(-details.delta.dy),
          onVerticalDragEnd: (_) => zoomBox.save(),
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Row(
                children: [
                  button(
                    LucideIcons.arrowLeft,
                    'Back along the line',
                    zoomBox.canGoLeft ? zoomBox.left : null,
                  ),
                  button(
                    LucideIcons.arrowRight,
                    'On along the line',
                    zoomBox.canGoRight ? zoomBox.right : null,
                  ),
                  button(
                    LucideIcons.cornerDownLeft,
                    'Next line',
                    zoomBox.canStartLine ? zoomBox.nextLine : null,
                  ),
                  const Spacer(),
                  button(
                    LucideIcons.zoomOut,
                    'Smaller',
                    zoomBox.canZoomOut ? zoomBox.zoomOut : null,
                  ),
                  button(
                    LucideIcons.zoomIn,
                    'Bigger',
                    zoomBox.canZoomIn ? zoomBox.zoomIn : null,
                  ),
                  button(
                    LucideIcons.settings2,
                    'Zoom window settings',
                    () => showZoomBoxSettings(context, zoomBox),
                  ),
                  button(LucideIcons.x, 'Close the zoom window', onClose),
                ],
              ),
              // Shows that the bar can be dragged.
              Semantics(
                container: true,
                slider: true,
                label: 'Height of the zoom window',
                value: '${(zoomBox.heightIn(room) / room * 100).round()}%',
                increasedValue: 'higher',
                decreasedValue: 'lower',
                onIncrease: () => step(room * 0.05),
                onDecrease: () => step(-room * 0.05),
                child: IgnorePointer(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(top: 3),
                    decoration: BoxDecoration(
                      color: colors.outline,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The part of the page the box shows, to write on.
class _WritingArea extends StatefulWidget {
  const _WritingArea({
    required this.zoomBox,
    required this.editor,
    required this.pens,
    required this.onQuickTouch,
  });

  final ZoomBoxViewModel zoomBox;
  final EditorViewModel editor;
  final PenWatch pens;
  final ValueChanged<QuickTouch> onQuickTouch;

  @override
  State<_WritingArea> createState() => _WritingAreaState();
}

class _WritingAreaState extends State<_WritingArea>
    with SingleTickerProviderStateMixin {
  late final _glide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  )..addListener(_onGlideTick);
  int _glides = 0;

  late final _quickTouches = QuickTouchDetector(
    pens: widget.pens,
    onTouch: (touch) {
      // A finger held on a selection is about to drag it.
      if (touch == QuickTouch.fingerHold && widget.editor.dragsWithFinger) {
        return;
      }
      widget.onQuickTouch(touch);
    },
  );

  // The fingers moving what the box shows.
  Offset _lastFocal = Offset.zero;
  double _zoomAtStart = 1;
  bool _handRests = false;
  bool _dragged = false;

  @override
  void initState() {
    super.initState();
    _glides = widget.zoomBox.glides;
    widget.zoomBox.addListener(_onMoved);
  }

  @override
  void didUpdateWidget(_WritingArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.zoomBox == widget.zoomBox) return;
    oldWidget.zoomBox.removeListener(_onMoved);
    _glides = widget.zoomBox.glides;
    widget.zoomBox.addListener(_onMoved);
  }

  @override
  void dispose() {
    widget.zoomBox.removeListener(_onMoved);
    _glide.dispose();
    _quickTouches.dispose();
    super.dispose();
  }

  /// Starts a glide when the box set off for somewhere, and stops it when
  /// it stays where it is instead.
  void _onMoved() {
    if (widget.zoomBox.glides != _glides) {
      _glides = widget.zoomBox.glides;
      unawaited(_glide.forward(from: 0));
    } else if (!widget.zoomBox.isGliding && _glide.isAnimating) {
      _glide.stop();
    }
  }

  void _onGlideTick() =>
      widget.zoomBox.glide(Curves.easeInOut.transform(_glide.value));

  bool get _oneFingerMoves =>
      !widget.editor.drawWithFinger && !widget.editor.handPicked;

  void _onScaleStart(ScaleStartDetails details) {
    _handRests = widget.pens.isDown;
    _dragged = false;
    _lastFocal = details.localFocalPoint;
    _zoomAtStart = widget.zoomBox.settings.zoom;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    if (widget.pens.isDown) _handRests = true;
    final focal = details.localFocalPoint;
    final fingers = details.pointerCount;
    if (!_handRests &&
        !widget.editor.dragsWithFinger &&
        (fingers >= 2 || _oneFingerMoves)) {
      _dragged = true;
      widget.zoomBox.drag(
        _lastFocal,
        focal,
        zoom: fingers >= 2 ? _zoomAtStart * details.scale : null,
      );
    }
    _lastFocal = focal;
  }

  void _onScaleEnd(ScaleEndDetails details) {
    if (_dragged) widget.zoomBox.save();
    _dragged = false;
  }

  void _onPointerDown(PointerDownEvent event) {
    _quickTouches
      ..touches = {
        for (final touch in widget.editor.quickTouches.used)
          // A finger that draws can't be held still to do something else.
          if (touch != QuickTouch.fingerHold || _oneFingerMoves) touch,
      }
      ..down(event);
  }

  void _onPointerGone(PointerEvent event) => switch (event) {
    PointerUpEvent() => _quickTouches.up(event),
    PointerCancelEvent() => _quickTouches.cancel(event),
    _ => null,
  };

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (_) => widget.zoomBox.drag(event.scrollDelta, Offset.zero),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colors.surfaceContainerHighest,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final zoomBox = widget.zoomBox..layOut(constraints.biggest);
          return Semantics(
            container: true,
            label:
                'Zoom window. What you write here comes out small on the page.',
            child: Listener(
              onPointerDown: _onPointerDown,
              onPointerMove: _quickTouches.move,
              onPointerUp: _onPointerGone,
              onPointerCancel: _onPointerGone,
              onPointerSignal: _onPointerSignal,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                supportedDevices: const {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.trackpad,
                },
                onScaleStart: _onScaleStart,
                onScaleUpdate: _onScaleUpdate,
                onScaleEnd: _onScaleEnd,
                child: ClipRect(
                  child: Stack(
                    children: [
                      _page(context),
                      if (zoomBox.settings.movesOn)
                        if (zoomBox.frame case final frame?)
                          Positioned(
                            top: 0,
                            bottom: 0,
                            right: 0,
                            width: constraints.maxWidth * frame.zoneNow,
                            child: const IgnorePointer(child: _MovesOnHere()),
                          ),
                      if (!zoomBox.settings.isKnown)
                        const Positioned.fill(
                          child: IgnorePointer(child: _WhatItDoes()),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _page(BuildContext context) {
    final (zoomBox, editor) = (widget.zoomBox, widget.editor);
    final (page, frame) = (zoomBox.page, zoomBox.frame);
    if (page == null || frame == null) return const SizedBox.shrink();
    final scale = zoomBox.scale;
    return Positioned(
      key: ValueKey(page.pageId),
      left: -frame.at.dx * scale,
      top: -frame.at.dy * scale,
      width: page.width * scale,
      height: page.height * scale,
      child: ExcludeSemantics(
        child: ShownPage(
          viewModel: editor,
          page: page,
          child: PageCanvas(
            ink: page,
            pictures: editor.pictures,
            plannerFill: editor.plannerFill,
            onPointerDown: (pointer) {
              editor.pointerDown(page, pointer, inZoomBox: true);
              zoomBox.penDown();
            },
            onPointerMove: (pointer, _) {
              editor.pointerMove(pointer);
              if (editor.isWriting(pointer.pointer)) zoomBox.wroteAt(pointer.x);
            },
            onPointerUp: (pointer, _) {
              final wrote = editor.isWriting(pointer.pointer);
              editor.pointerUp(pointer);
              zoomBox.penUp(wrote: wrote);
            },
            onPointerCancel: (pointer) {
              editor.pointerCancel(pointer);
              zoomBox.penUp(wrote: false);
            },
          ),
        ),
      ),
    );
  }
}

/// Shades the end of the box, where writing moves it on.
class _MovesOnHere extends StatelessWidget {
  const _MovesOnHere();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        border: Border(left: BorderSide(color: color.withValues(alpha: 0.3))),
      ),
    );
  }
}

/// Says what the box is for, until the user has written in it.
class _WhatItDoes extends StatelessWidget {
  const _WhatItDoes();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        child: Container(
          margin: const EdgeInsets.all(8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          constraints: const BoxConstraints(maxWidth: 420),
          decoration: BoxDecoration(
            color: colors.inverseSurface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            'Write big here. It comes out small in the frame on the page. '
            'Drag the frame to write somewhere else.',
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.onInverseSurface),
          ),
        ),
      ),
    );
  }
}

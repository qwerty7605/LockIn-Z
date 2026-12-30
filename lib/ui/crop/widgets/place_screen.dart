import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/semantics.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/picture_place.dart';
import '../../core/choice_bar.dart';
import '../view_models/place_view_model.dart';
import 'picture_page.dart';

/// Has the user move and zoom the picture [loadPicture] gives in a frame of
/// [shape], such as a notebook's cover, starting from [place]. Returns the
/// place they picked, or null if they cancel. [title] says what the picture
/// is for.
///
/// [frame] draws the frame as it will look with the picture in a place, so
/// what else is on it shows too. With [fill] and [whole], the names of the
/// two, the user can also have the whole picture show.
Future<PicturePlace?> showPlaceScreen(
  BuildContext context, {
  required String title,
  required PicturePlace place,
  required Size shape,
  required Future<ui.Image> Function() loadPicture,
  required Widget Function(BuildContext context, PicturePlace place) frame,
  ({String fill, String whole})? choices,
}) => Navigator.of(context).push(
  MaterialPageRoute<PicturePlace>(
    fullscreenDialog: true,
    builder: (_) => ChangeNotifierProvider(
      // Loaded only now, so a failure has the screen to show it.
      create: (_) => PlaceViewModel(place: place, picture: loadPicture()),
      child: PlaceScreen(
        title: title,
        shape: shape,
        frame: frame,
        choices: choices,
      ),
    ),
  ),
);

/// A frame in the middle, with the picture in it and what's cut from it
/// faint around it. The frame stays where it is; the picture moves.
class PlaceScreen extends StatelessWidget {
  const PlaceScreen({
    super.key,
    required this.title,
    required this.shape,
    required this.frame,
    this.choices,
  });

  final String title;
  final Size shape;
  final Widget Function(BuildContext context, PicturePlace place) frame;
  final ({String fill, String whole})? choices;

  /// How wide the controls are at most, and beside the picture on a wide
  /// screen.
  static const _controlsWidth = 360.0;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<PlaceViewModel>();
    return PicturePage(
      title: title,
      viewModel: viewModel,
      onDone: () => Navigator.pop(context, viewModel.place),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > constraints.maxHeight;
            return Flex(
              direction: isWide ? Axis.horizontal : Axis.vertical,
              children: [
                Expanded(
                  child: _Stage(shape: shape, frame: frame),
                ),
                SizedBox(
                  width: isWide ? _controlsWidth : null,
                  child: Center(
                    heightFactor: isWide ? null : 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: _controlsWidth,
                      ),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                        child: _Controls(shape: shape, choices: choices),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The frame with the picture in it, to drag and pinch anywhere.
class _Stage extends StatelessWidget {
  const _Stage({required this.shape, required this.frame});

  final Size shape;
  final Widget Function(BuildContext context, PicturePlace place) frame;

  /// Around the frame at least, where what's cut from the picture shows.
  static const _margin = 32.0;

  static const _corners = BorderRadius.all(Radius.circular(12));

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<PlaceViewModel>();
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final all = Offset.zero & constraints.biggest;
        final room = Rect.fromCenter(
          center: all.center,
          width: math.max(0, all.width - 2 * _margin),
          height: math.max(0, all.height - 2 * _margin),
        );
        final at = Alignment.center.inscribe(
          applyBoxFit(BoxFit.contain, shape, room.size).destination,
          room,
        );
        final place = viewModel.place;
        final picture = viewModel.picture!;
        void nudge(Offset direction) => viewModel.nudge(direction, shape);
        return Semantics(
          container: true,
          label: 'The photo in its frame',
          customSemanticsActions: {
            if (!place.whole)
              for (final (name, direction) in const [
                ('Move left', Offset(-1, 0)),
                ('Move right', Offset(1, 0)),
                ('Move up', Offset(0, -1)),
                ('Move down', Offset(0, 1)),
              ])
                CustomSemanticsAction(label: name): () => nudge(direction),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: (details) =>
                viewModel.startMove(details.localFocalPoint - at.topLeft),
            onScaleUpdate: (details) => viewModel.moveTo(
              details.localFocalPoint - at.topLeft,
              at.size,
              scale: details.scale,
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: PlacePainter(
                      picture: picture,
                      at: place
                          .rectIn(
                            at.size,
                            Size(
                              picture.width.toDouble(),
                              picture.height.toDouble(),
                            ),
                          )
                          .shift(at.topLeft),
                      veil: colors.surface.withValues(alpha: 0.7),
                    ),
                  ),
                ),
                Positioned.fromRect(
                  rect: at,
                  child: Container(
                    foregroundDecoration: BoxDecoration(
                      borderRadius: _corners,
                      border: Border.all(color: colors.primary, width: 2),
                    ),
                    child: ClipRRect(
                      borderRadius: _corners,
                      child: ExcludeSemantics(child: frame(context, place)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Paints all of [picture] in the rectangle [at], faint under [veil]. The
/// frame goes over the part that shows.
class PlacePainter extends CustomPainter {
  const PlacePainter({
    required this.picture,
    required this.at,
    required this.veil,
  });

  final ui.Image picture;
  final Rect at;
  final Color veil;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas
      ..clipRect(all)
      ..drawImageRect(
        picture,
        Offset.zero & Size(picture.width.toDouble(), picture.height.toDouble()),
        at,
        Paint()..filterQuality = FilterQuality.medium,
      )
      ..drawRect(all, Paint()..color = veil);
  }

  @override
  bool shouldRepaint(PlacePainter old) =>
      old.picture != picture || old.at != at || old.veil != veil;
}

/// How much closer the picture is, and whether it fills the frame.
class _Controls extends StatelessWidget {
  const _Controls({required this.shape, required this.choices});

  final Size shape;
  final ({String fill, String whole})? choices;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<PlaceViewModel>();
    final theme = Theme.of(context);
    final PicturePlace(:zoom, :whole) = viewModel.place;
    final iconColor = whole ? theme.disabledColor : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (choices case (:final fill, whole: final all)) ...[
          ChoiceBar(
            choices: {false: fill, true: all},
            picked: whole,
            onPicked: (value) => viewModel.whole = value,
          ),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            Icon(LucideIcons.zoomOut, color: iconColor),
            Expanded(
              child: Semantics(
                label: 'Zoom',
                child: Slider(
                  value: zoom,
                  min: 1,
                  max: PicturePlace.maxZoom,
                  semanticFormatterCallback: (value) =>
                      '${(value * 100).round()}%',
                  onChanged: whole
                      ? null
                      : (value) => viewModel.zoomTo(value, shape),
                ),
              ),
            ),
            Icon(LucideIcons.zoomIn, color: iconColor),
          ],
        ),
        // Keeps its room, so nothing moves when it doesn't apply.
        Visibility(
          visible: !whole,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: Text(
            'Drag to move. Pinch or slide to zoom.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

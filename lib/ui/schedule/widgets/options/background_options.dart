import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/repositories/schedule_photo_repository.dart';
import '../../../../domain/models/class_schedule.dart';
import '../../../core/even.dart';
import '../../../crop/widgets/place_screen.dart';
import '../../drawing/schedule_backdrop.dart';
import '../../drawing/schedule_pen.dart';
import '../../view_models/schedule_view_model.dart';
import '../schedule_picture.dart';
import 'option_widgets.dart';

/// Has the user pick a photo for the picture, and says so if it can't be
/// opened.
Future<void> choosePhoto(BuildContext context) async {
  final viewModel = context.read<ScheduleViewModel>();
  final messenger = ScaffoldMessenger.of(context);
  try {
    await viewModel.choosePhoto();
  } on NotAPictureException {
    messenger.showSnackBar(
      const SnackBar(content: Text("Couldn't open that picture.")),
    );
  } catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stackTrace),
    );
    messenger.showSnackBar(
      const SnackBar(content: Text("Couldn't open your pictures.")),
    );
  }
}

/// What's behind the classes: a color, a pattern or the user's photo, and a
/// sheet between.
class BackgroundOptions extends StatelessWidget {
  const BackgroundOptions({super.key, required this.schedule});

  final ClassSchedule schedule;

  static const _tileWidth = 72.0;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ScheduleViewModel>();
    final design = schedule.look.design;
    final photo = viewModel.photo;
    final backdrops = [
      if (viewModel.canHavePhoto) ScheduleBackdrop.photo,
      for (final each in ScheduleBackdrop.values)
        if (each != ScheduleBackdrop.photo) each,
    ];
    return OptionList(
      children: [
        OptionGroup(
          title: 'Behind the classes',
          children: [
            OptionTiles(
              picked: backdrops.indexOf(design.backdrop),
              tileWidth: _tileWidth,
              children: [
                for (final backdrop in backdrops)
                  OptionTile(
                    label: backdrop.label,
                    labelLines: 2,
                    selected: backdrop == design.backdrop,
                    width: _tileWidth,
                    onTap: () =>
                        backdrop == ScheduleBackdrop.photo && photo == null
                        ? choosePhoto(context)
                        : viewModel.setDesign(
                            design.copyWith(backdrop: backdrop),
                          ),
                    child: _Sample(
                      schedule: schedule,
                      backdrop: backdrop,
                      photo: photo,
                    ),
                  ),
              ],
            ),
          ],
        ),
        if (design.backdrop == ScheduleBackdrop.photo && viewModel.canHavePhoto)
          _PhotoOptions(schedule: schedule, photo: photo),
        OptionGroup(
          title: 'Sheet under the classes',
          children: [
            OptionChips(
              values: SchedulePanel.values,
              selected: design.panel,
              labelOf: (value) => value.label,
              onSelected: (value) =>
                  viewModel.setDesign(design.copyWith(panel: value)),
            ),
            if (design.panel != SchedulePanel.none)
              OptionSlider(
                label: 'Tilt',
                value: design.tilt,
                min: -ScheduleDesign.maxTilt,
                max: ScheduleDesign.maxTilt,
                // Straight is easy to find.
                onChanged: (value) => viewModel.setDesign(
                  design.copyWith(tilt: value.abs() < 0.4 ? 0 : value),
                  part: 'tilt',
                ),
                onEnd: viewModel.endPart,
              ),
          ],
        ),
      ],
    );
  }
}

/// The user's photo: another one, the part of it that shows, and how much
/// it's faded and blurred.
class _PhotoOptions extends StatelessWidget {
  const _PhotoOptions({required this.schedule, required this.photo});

  final ClassSchedule schedule;
  final OpenedPhoto? photo;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<ScheduleViewModel>();
    final design = schedule.look.design;
    final (photo, kept) = (this.photo, schedule.look.photo);
    return OptionGroup(
      title: 'Your photo',
      children: [
        EvenRow(
          children: [
            FilledButton.tonalIcon(
              icon: const Icon(LucideIcons.imagePlus),
              label: Text(photo == null ? 'Choose a photo' : 'Choose another'),
              onPressed: () => choosePhoto(context),
            ),
            if (photo != null && kept != null)
              FilledButton.tonalIcon(
                icon: const Icon(LucideIcons.move),
                label: const Text('Move and zoom'),
                onPressed: () => _place(context, photo, kept),
              ),
          ],
        ),
        if (photo != null && kept != null) ...[
          const SizedBox(height: 8),
          OptionSlider(
            label: 'Fade',
            value: design.dim,
            max: 0.9,
            onChanged: (value) =>
                viewModel.setDesign(design.copyWith(dim: value), part: 'dim'),
            onEnd: viewModel.endPart,
          ),
          OptionSlider(
            label: 'Blur',
            value: design.blur,
            onChanged: (value) =>
                viewModel.setDesign(design.copyWith(blur: value), part: 'blur'),
            onEnd: viewModel.endPart,
          ),
        ],
      ],
    );
  }

  /// Has the user pick which part of [photo] is behind the classes, with the
  /// classes over it.
  Future<void> _place(
    BuildContext context,
    OpenedPhoto photo,
    SchedulePhoto kept,
  ) async {
    final viewModel = context.read<ScheduleViewModel>();
    final size = schedule.look.size;
    final place = await showPlaceScreen(
      context,
      title: 'Background',
      place: kept.place,
      shape: Size(size.width.toDouble(), size.height.toDouble()),
      // The page closes its own.
      loadPicture: () async => photo.image.clone(),
      frame: (context, place) => SchedulePreview(
        schedule: schedule.copyWith(
          look: schedule.look.copyWith(
            photo: SchedulePhoto(kept.id, place: place),
          ),
        ),
        photo: photo,
        showsClock: true,
      ),
    );
    if (place == null) return;
    // What changed under the page meanwhile stays.
    final look = viewModel.schedule?.look;
    if (look == null || look.photo?.id != kept.id) return;
    viewModel.setLook(
      look.copyWith(photo: SchedulePhoto(kept.id, place: place)),
    );
  }
}

/// A piece of a background in the design's colors.
class _Sample extends StatelessWidget {
  const _Sample({
    required this.schedule,
    required this.backdrop,
    required this.photo,
  });

  final ClassSchedule schedule;
  final ScheduleBackdrop backdrop;
  final OpenedPhoto? photo;

  @override
  Widget build(BuildContext context) {
    const side = BackgroundOptions._tileWidth;
    if (backdrop == ScheduleBackdrop.photo && photo == null) {
      return Container(
        width: side,
        height: side,
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        child: const Icon(LucideIcons.imagePlus),
      );
    }
    return RepaintBoundary(
      child: CustomPaint(
        size: const Size.square(side),
        painter: _SamplePainter(
          schedule.look.design.copyWith(backdrop: backdrop),
          schedule.look.photo,
          photo,
        ),
      ),
    );
  }
}

class _SamplePainter extends CustomPainter {
  const _SamplePainter(this.design, this.place, this.photo);

  final ScheduleDesign design;
  final SchedulePhoto? place;
  final OpenedPhoto? photo;

  @override
  void paint(Canvas canvas, Size size) {
    // The whole of some; of small patterns a corner, to see what they are.
    final share = switch (design.backdrop) {
      ScheduleBackdrop.plain ||
      ScheduleBackdrop.blend ||
      ScheduleBackdrop.glow ||
      ScheduleBackdrop.waves ||
      ScheduleBackdrop.rays ||
      ScheduleBackdrop.clouds ||
      ScheduleBackdrop.leaves ||
      ScheduleBackdrop.photo => 1.0,
      ScheduleBackdrop.stars => 0.6,
      _ => 0.36,
    };
    final whole = size / share;
    final pen = SchedulePen(
      ClassSchedule(
        id: '',
        look: ScheduleLook(
          design: design,
          size: ScheduleSize.square,
          photo: place,
        ),
      ),
      whole,
      photo: photo,
      // There are none to read on it.
      onPhoto: const [],
    );
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    paintBackdrop(canvas, pen);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SamplePainter oldDelegate) =>
      oldDelegate.design != design ||
      oldDelegate.photo != photo ||
      oldDelegate.place != place;
}

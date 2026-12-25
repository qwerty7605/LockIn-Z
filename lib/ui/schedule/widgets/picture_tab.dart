import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../data/services/picture_gallery.dart';
import '../../../data/services/wallpapers.dart';
import '../../../domain/models/class_schedule.dart';
import '../../core/layout/window_size.dart';
import '../../core/screen_title.dart';
import '../../core/side_scroll.dart';
import '../view_models/schedule_view_model.dart';
import 'options/background_options.dart';
import 'options/color_options.dart';
import 'options/design_options.dart';
import 'options/drawing_options.dart';
import 'options/layout_options.dart';
import 'options/letter_options.dart';
import 'options/size_options.dart';
import 'options/word_options.dart';
import 'schedule_picture.dart';
import 'schedule_thumb.dart';

/// The kinds of options, one of which shows at a time.
enum _Section {
  designs('Designs', LucideIcons.layoutTemplate),
  colors('Colors', LucideIcons.palette),
  background('Background', LucideIcons.image),
  letters('Letters', LucideIcons.type),
  words('Words', LucideIcons.pencilLine),
  layout('Layout', LucideIcons.layoutGrid),
  drawings('Drawings', LucideIcons.flower2),
  size('Size', LucideIcons.smartphone);

  const _Section(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// The schedule's picture, which stays in sight, and everything about it
/// that can be changed.
class PictureTab extends StatefulWidget {
  const PictureTab({super.key, required this.schedule});

  final ClassSchedule schedule;

  @override
  State<PictureTab> createState() => _PictureTabState();
}

class _PictureTabState extends State<PictureTab>
    with AutomaticKeepAliveClientMixin {
  final _thumbs = ScheduleThumbs();
  var _section = _Section.designs;
  var _filter = DesignOptions.all;

  /// The least width the options need beside the picture.
  static const _optionsWidth = 340.0;

  /// The height the options get under the picture where they can: enough for
  /// the designs with the buttons for them.
  static const _optionsHeight = 340.0;

  /// The least height the picture keeps for that.
  static const _pictureHeight = 240.0;

  /// Where the user was stays while they look at the classes.
  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _thumbs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final schedule = widget.schedule;
    Widget options({required bool showsSections}) => Column(
      children: [
        if (showsSections) ...[
          _SectionBar(
            section: _section,
            onSection: (section) => setState(() => _section = section),
          ),
          const Divider(height: 1),
        ],
        Expanded(
          child: KeyedSubtree(
            key: ValueKey(_section),
            child: switch (_section) {
              _Section.designs => DesignOptions(
                schedule: schedule,
                thumbs: _thumbs,
                filter: _filter,
                onFilter: (filter) => setState(() => _filter = filter),
              ),
              _Section.colors => ColorOptions(schedule: schedule),
              _Section.background => BackgroundOptions(schedule: schedule),
              _Section.letters => LetterOptions(schedule: schedule),
              _Section.words => WordOptions(schedule: schedule),
              _Section.layout => LayoutOptions(
                schedule: schedule,
                thumbs: _thumbs,
              ),
              _Section.drawings => DrawingOptions(schedule: schedule),
              _Section.size => SizeOptions(schedule: schedule),
            },
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // The room there is besides the phone's own bars.
        final bars = MediaQuery.paddingOf(context);
        final Size(:width, :height) = bars.deflateSize(constraints.biggest);
        final size = schedule.look.size;
        // Over the options it gets part of the height, less while the
        // keyboard is up; beside them all of it, and the width that takes.
        final over = Size(
          width,
          height < 480
              ? height * 0.36
              : math.min(
                  height * 0.46,
                  math.max(_pictureHeight, height - _optionsHeight),
                ),
        );
        final beside = Size(
          math.min(
            width - _optionsWidth,
            _PreviewArea.widthFor(size, height: height),
          ),
          height,
        );
        final isBeside =
            _PreviewArea.scaleOf(size, beside) >
            _PreviewArea.scaleOf(size, over);
        // Without the sections there's room for the words being typed.
        final showsSections = height > (isBeside ? 200 : 300);
        if (isBeside) {
          return Row(
            children: [
              SizedBox(
                width: beside.width + bars.left,
                child: _PreviewArea(
                  schedule: schedule,
                  padding: bars.copyWith(right: 0),
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: Padding(
                  padding: bars.copyWith(left: 0),
                  child: options(showsSections: showsSections),
                ),
              ),
            ],
          );
        }
        return Column(
          children: [
            SizedBox(
              height: over.height,
              child: _PreviewArea(
                schedule: schedule,
                padding: bars.copyWith(bottom: 0),
              ),
            ),
            Expanded(
              child: Padding(
                padding: bars,
                child: options(showsSections: showsSections),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The picture between the buttons for it.
class _PreviewArea extends StatelessWidget {
  const _PreviewArea({required this.schedule, required this.padding});

  final ClassSchedule schedule;
  final EdgeInsets padding;

  /// The space over and under the picture.
  static const _margin = 12.0;

  /// How large a picture of [size] gets in [area], between the buttons.
  static double scaleOf(ScheduleSize size, Size area) => math.min(
    (area.width - 2 * _Buttons.width) / size.width,
    (area.height - 2 * _margin) / size.height,
  );

  /// The width that shows a picture of [size] as high as [height] lets it.
  static double widthFor(ScheduleSize size, {required double height}) =>
      (height - 2 * _margin) * size.width / size.height +
      2 * (_Buttons.width + _margin);

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ScheduleViewModel>();
    final wantsPhoto =
        viewModel.canHavePhoto &&
        !viewModel.isBusy &&
        schedule.look.design.backdrop == ScheduleBackdrop.photo &&
        schedule.look.photo == null;
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      padding: padding,
      child: Row(
        children: [
          _Buttons([
            _SideButton(
              icon: LucideIcons.undo2,
              label: 'Undo',
              onPressed: viewModel.canUndo ? viewModel.undo : null,
            ),
            _SideButton(
              icon: LucideIcons.redo2,
              label: 'Redo',
              onPressed: viewModel.canRedo ? viewModel.redo : null,
            ),
            _SideButton(
              icon: LucideIcons.expand,
              label: 'Zoom',
              tooltip: 'See the whole picture',
              onPressed: () => _showWhole(context),
            ),
          ]),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: _margin),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Center(
                    child: GestureDetector(
                      onTap: () => _showWhole(context),
                      child: SchedulePreview(
                        schedule: schedule,
                        photo: viewModel.photo,
                        showsClock: true,
                      ),
                    ),
                  ),
                  if (wantsPhoto)
                    Positioned(
                      bottom: 12,
                      child: FilledButton.icon(
                        icon: const Icon(LucideIcons.imagePlus),
                        label: const Text('Add your photo'),
                        onPressed: () => choosePhoto(context),
                      ),
                    ),
                ],
              ),
            ),
          ),
          _Buttons([
            _SideButton(
              icon: LucideIcons.download,
              label: 'Save',
              tooltip: 'Save to gallery',
              isMain: true,
              onPressed: viewModel.isBusy ? null : () => savePicture(context),
            ),
            if (viewModel.canSetWallpaper)
              _SideButton(
                icon: LucideIcons.wallpaper,
                label: 'Wallpaper',
                tooltip: 'Use as wallpaper',
                onPressed: viewModel.isBusy
                    ? null
                    : () => chooseWallpaper(context),
              ),
            _SideButton(
              icon: LucideIcons.share2,
              label: 'Share',
              onPressed: viewModel.isBusy ? null : () => sharePicture(context),
            ),
          ]),
        ],
      ),
    );
  }
}

/// Buttons above each other, at a side of the picture.
class _Buttons extends StatelessWidget {
  const _Buttons(this.children);

  final List<Widget> children;

  static const width = 68.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    ),
  );
}

/// A button with its name under it.
class _SideButton extends StatelessWidget {
  const _SideButton({
    required this.icon,
    required this.label,
    this.tooltip,
    this.isMain = false,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final String? tooltip;
  final bool isMain;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurface;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isMain)
              IconButton.filled(
                tooltip: tooltip ?? label,
                icon: Icon(icon),
                onPressed: onPressed,
              )
            else
              IconButton(
                tooltip: tooltip ?? label,
                icon: Icon(icon),
                onPressed: onPressed,
              ),
            ExcludeSemantics(
              child: GestureDetector(
                onTap: onPressed,
                child: Padding(
                  // Keeps long ones off the edge of the screen.
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: onPressed == null
                            ? color.withValues(alpha: 0.38)
                            : color,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The kinds of options, to scroll sideways where they don't all fit.
class _SectionBar extends StatefulWidget {
  const _SectionBar({required this.section, required this.onSection});

  final _Section section;
  final ValueChanged<_Section> onSection;

  @override
  State<_SectionBar> createState() => _SectionBarState();
}

class _SectionBarState extends State<_SectionBar> {
  static const _side = 4.0;

  /// The space left and right of each button where they all fit.
  static const _space = 6.0;

  /// How wide each button is without that space.
  late List<double> _widths;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _widths = [
      for (final each in _Section.values) _SectionButton.widthOf(context, each),
    ];
  }

  /// The space left and right of each button in a bar as wide as [room]. If
  /// they don't all fit, it's what cuts one in half at the end, near
  /// [_space]: after a whole one, nothing would show that more follow.
  double _spaceFor(double room) {
    final all = _widths.fold(0.0, (sum, each) => sum + each);
    if (all + 2 * _space * _widths.length + 2 * _side <= room) return _space;
    var best = double.infinity;
    var before = _side;
    for (final (i, width) in _widths.indexed) {
      final space = (room - before - width / 2) / (2 * i + 1);
      if ((space - _space).abs() < (best - _space).abs()) best = space;
      before += width;
    }
    return best.clamp(2, 2 * _space);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final space = _spaceFor(constraints.maxWidth);
      return SideScroll(
        padding: const EdgeInsets.symmetric(horizontal: _side),
        children: [
          for (final (i, each) in _Section.values.indexed)
            _SectionButton(
              section: each,
              isPicked: each == widget.section,
              width: _widths[i],
              space: space,
              onTap: () => widget.onSection(each),
            ),
        ],
      );
    },
  );
}

class _SectionButton extends StatelessWidget {
  const _SectionButton({
    required this.section,
    required this.isPicked,
    required this.width,
    required this.space,
    required this.onTap,
  });

  final _Section section;
  final bool isPicked;

  /// See [widthOf].
  final double width;

  /// The space left and right of it, which can be tapped too.
  final double space;
  final VoidCallback onTap;

  static TextStyle? _nameStyle(BuildContext context, {required bool isPicked}) {
    final theme = Theme.of(context);
    return theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurface,
      fontWeight: isPicked ? FontWeight.w700 : null,
    );
  }

  /// The width for its icon and its name, also while that's bold.
  static double widthOf(BuildContext context, _Section section) {
    final name = TextPainter(
      text: TextSpan(
        text: section.label,
        style: DefaultTextStyle.of(context).style
            .merge(_nameStyle(context, isPicked: true)),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = math.max(54.0, name.width.ceilToDouble());
    name.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: isPicked,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          onTap();
          // All of it in sight, if it was half past the edge.
          Scrollable.ensureVisible(
            context,
            alignment: 0.5,
            duration: const Duration(milliseconds: 200),
          );
        },
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: space, vertical: 8),
          child: SizedBox(
            width: width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isPicked ? scheme.secondaryContainer : null,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    section.icon,
                    size: 22,
                    color: isPicked
                        ? scheme.onSecondaryContainer
                        : scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  section.label,
                  maxLines: 1,
                  style: _nameStyle(context, isPicked: isPicked),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the picture over the whole screen, to zoom into.
Future<void> _showWhole(BuildContext context) {
  final viewModel = context.read<ScheduleViewModel>();
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (context) => ChangeNotifierProvider.value(
        value: viewModel,
        child: const _WholePicture(),
      ),
    ),
  );
}

class _WholePicture extends StatelessWidget {
  const _WholePicture();

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ScheduleViewModel>();
    final schedule = viewModel.schedule;
    if (schedule == null) return const Scaffold();
    return Scaffold(
      appBar: AppBar(
        title: const ScreenTitle('Picture'),
        actions: [
          if (viewModel.canSetWallpaper)
            IconButton(
              tooltip: 'Use as wallpaper',
              icon: const Icon(LucideIcons.wallpaper),
              onPressed: viewModel.isBusy
                  ? null
                  : () => chooseWallpaper(context),
            ),
          IconButton(
            tooltip: 'Share',
            icon: const Icon(LucideIcons.share2),
            onPressed: viewModel.isBusy ? null : () => sharePicture(context),
          ),
          IconButton(
            tooltip: 'Save to gallery',
            icon: const Icon(LucideIcons.download),
            onPressed: viewModel.isBusy ? null : () => savePicture(context),
          ),
        ],
      ),
      body: InteractiveViewer(
        maxScale: 6,
        child: SizedBox.expand(
          child: Padding(
            padding:
                const EdgeInsets.fromLTRB(16, 8, 16, 16) +
                MediaQuery.paddingOf(context).copyWith(top: 0),
            child: Center(
              child: SchedulePreview(
                schedule: schedule,
                photo: viewModel.photo,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Saves the picture of the schedule shown to the gallery, and says how it
/// went.
Future<void> savePicture(BuildContext context) async {
  final viewModel = context.read<ScheduleViewModel>();
  final messenger = ScaffoldMessenger.of(context);
  final device = deviceName(context);
  try {
    await viewModel.savePicture(schedulePng);
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Saved to your gallery, in the LockIn Z album.'),
      ),
    );
  } on GalleryException catch (error) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(switch (error.problem) {
          GalleryProblem.notAllowed =>
            "LockIn Z isn't allowed to save pictures. Allow it in your "
                "$device's settings, then try again.",
          GalleryProblem.full => 'Your $device is full. Free some space first.',
          GalleryProblem.other => "Couldn't save the picture.",
        }),
      ),
    );
  } catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stackTrace),
    );
    messenger.showSnackBar(
      const SnackBar(content: Text("Couldn't save the picture.")),
    );
  }
}

/// Asks where the picture goes as a wallpaper, puts it there, and says how
/// it went.
Future<void> chooseWallpaper(BuildContext context) async {
  final viewModel = context.read<ScheduleViewModel>();
  final messenger = ScaffoldMessenger.of(context);
  final device = deviceName(context);
  final place = await showModalBottomSheet<WallpaperPlace>(
    context: context,
    isScrollControlled: true,
    builder: (context) => const _WallpaperSheet(),
  );
  if (place == null) return;
  messenger.clearSnackBars();
  try {
    final answer = await viewModel.setWallpaper(
      schedulePng,
      place,
      phone: device == 'phone',
    );
    final where = switch (place) {
      WallpaperPlace.lock => 'Your lock screen shows',
      WallpaperPlace.home => 'Your home screen shows',
      WallpaperPlace.both => 'Your lock screen and home screen show',
    };
    messenger.showSnackBar(
      SnackBar(
        content: Text(switch (answer) {
          WallpaperAnswer.set => '$where your classes now.',
          WallpaperAnswer.maybeSet =>
            '$where your classes now. If the lock screen kept its old '
                'picture, tap Save, then set it from your gallery.',
          WallpaperAnswer.refused =>
            "Your $device didn't take it. Tap Save, then set it as "
                'wallpaper from your gallery.',
        }),
        duration: answer == WallpaperAnswer.set
            ? const Duration(seconds: 4)
            : const Duration(seconds: 10),
      ),
    );
  } catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stackTrace),
    );
    messenger.showSnackBar(
      const SnackBar(content: Text("Couldn't make it your wallpaper.")),
    );
  }
}

/// Where a wallpaper can go.
class _WallpaperSheet extends StatelessWidget {
  const _WallpaperSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: 16 + coveredBottom(context)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Use as wallpaper', style: theme.textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  // Tablets have one wallpaper for both ways they're held.
                  deviceName(context) == 'tablet'
                      ? 'It takes the place of the one you have now, and fits '
                            "your tablet's screen the way you hold it now. "
                            'When you turn it, only part of the picture shows.'
                      : 'It takes the place of the one you have now, and fits '
                            "your phone's screen.",
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          for (final (place, icon, label) in [
            (WallpaperPlace.lock, LucideIcons.lock, 'Lock screen'),
            (WallpaperPlace.home, LucideIcons.layoutGrid, 'Home screen'),
            (WallpaperPlace.both, deviceIcon(context), 'Both'),
          ])
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              leading: Icon(icon),
              title: Text(label),
              onTap: () => Navigator.pop(context, place),
            ),
        ],
      ),
    );
  }
}

/// Opens the phone's list of apps to share the picture to.
Future<void> sharePicture(BuildContext context) async {
  final viewModel = context.read<ScheduleViewModel>();
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  final messenger = ScaffoldMessenger.of(context);
  try {
    final bytes = await viewModel.drawPicture(schedulePng);
    if (bytes == null) return;
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            bytes,
            mimeType: 'image/png',
            name: 'Class schedule.png',
          ),
        ],
        fileNameOverrides: const ['Class schedule.png'],
        sharePositionOrigin: origin,
      ),
    );
  } catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stackTrace),
    );
    messenger.showSnackBar(
      const SnackBar(content: Text("Couldn't share the picture.")),
    );
  }
}

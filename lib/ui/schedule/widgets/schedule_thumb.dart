import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../domain/models/class_schedule.dart';
import '../drawing/schedule_drawing.dart';
import '../drawing/schedule_pen.dart';

/// What a small picture shows, and how many pixels wide it is.
typedef _Thumb = (ClassSchedule schedule, OpenedPhoto? photo, int width);

/// Draws small pictures of schedules: one a frame, so that a screen full of
/// them doesn't hold up scrolling, and each only once while it's kept.
class ScheduleThumbs {
  ScheduleThumbs() {
    PaintingBinding.instance.systemFonts.addListener(_drawAgain);
  }

  /// Those drawn, the one shown last at the end.
  final _kept = <_Thumb, ui.Image>{};
  var _keptBytes = 0;

  /// About as many as the app has designs, on a phone.
  static const _mostBytes = 40 * 1000 * 1000;

  final _shown = <_ScheduleThumbState>{};
  final _waiting = <_ScheduleThumbState>{};
  bool _isFrameAsked = false;
  bool _isDisposed = false;

  void dispose() {
    _isDisposed = true;
    PaintingBinding.instance.systemFonts.removeListener(_drawAgain);
    _forget();
  }

  void _forget() {
    for (final image in _kept.values) {
      image.dispose();
    }
    _kept.clear();
    _keptBytes = 0;
  }

  /// One of the user's own fonts is ready: any picture may have words in it.
  void _drawAgain() {
    _forget();
    for (final state in _shown) {
      if (!_waiting.contains(state)) _waiting.add(state);
    }
    _askForFrame();
  }

  /// A copy of [thumb]'s picture, to dispose of; null if it isn't drawn yet.
  ui.Image? _find(_Thumb thumb) {
    final image = _kept.remove(thumb);
    if (image == null) return null;
    // Now the one shown last.
    _kept[thumb] = image;
    return image.clone();
  }

  void _askForFrame() {
    if (_isFrameAsked || _waiting.isEmpty || _isDisposed) return;
    _isFrameAsked = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _isFrameAsked = false;
        if (_isDisposed || _waiting.isEmpty) return;
        final next = _waiting.first;
        _waiting.remove(next);
        final thumb = next._thumb;
        if (_find(thumb) case final image?) {
          next._show(image);
        } else {
          final image = _draw(thumb);
          _kept[thumb] = image;
          _keptBytes += _bytesOf(image);
          next._show(image.clone());
          _dropOldest();
        }
        _askForFrame();
      })
      ..ensureVisualUpdate();
  }

  void _dropOldest() {
    while (_keptBytes > _mostBytes && _kept.length > 1) {
      final image = _kept.remove(_kept.keys.first)!;
      _keptBytes -= _bytesOf(image);
      image.dispose();
    }
  }

  static int _bytesOf(ui.Image image) => 4 * image.width * image.height;

  static ui.Image _draw(_Thumb thumb) {
    final (schedule, photo, width) = thumb;
    final size = schedule.look.size;
    final scale = width / size.width;
    final recorder = ui.PictureRecorder();
    paintSchedule(
      Canvas(recorder)..scale(scale),
      Size(size.width.toDouble(), size.height.toDouble()),
      schedule,
      photo: photo,
    );
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(width, (size.height * scale).round());
    } finally {
      picture.dispose();
    }
  }
}

/// A small picture of [schedule], [width] wide. Until it's drawn, only its
/// background's color shows.
class ScheduleThumb extends StatefulWidget {
  const ScheduleThumb({
    super.key,
    required this.thumbs,
    required this.schedule,
    this.photo,
    required this.width,
  });

  final ScheduleThumbs thumbs;
  final ClassSchedule schedule;
  final OpenedPhoto? photo;
  final double width;

  @override
  State<ScheduleThumb> createState() => _ScheduleThumbState();
}

class _ScheduleThumbState extends State<ScheduleThumb> {
  ui.Image? _image;
  late _Thumb _thumb;
  Timer? _settling;

  /// How long to wait for the next change before drawing one again, such as
  /// while a slider moves.
  static const _settleTime = Duration(milliseconds: 250);

  /// Sharper than this can't be told apart at this size.
  static const _sharpest = 2.5;

  _Thumb _wanted() {
    final sharpness = math.min(
      MediaQuery.devicePixelRatioOf(context),
      _sharpest,
    );
    return (
      widget.schedule,
      widget.photo,
      math.max(1, (widget.width * sharpness).round()),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.thumbs._shown.add(this);
    _update(_wanted(), isFirst: _image == null);
  }

  @override
  void didUpdateWidget(ScheduleThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    _update(_wanted());
  }

  void _update(_Thumb wanted, {bool isFirst = false}) {
    if (!isFirst && wanted == _thumb) return;
    _thumb = wanted;
    _settling?.cancel();
    final thumbs = widget.thumbs;
    if (thumbs._find(wanted) case final image?) {
      thumbs._waiting.remove(this);
      _image?.dispose();
      _image = image;
    } else if (_image == null) {
      _ask();
    } else {
      _settling = Timer(_settleTime, _ask);
    }
  }

  void _ask() {
    widget.thumbs
      .._waiting.add(this)
      .._askForFrame();
  }

  void _show(ui.Image image) {
    if (!mounted) return image.dispose();
    setState(() {
      _image?.dispose();
      _image = image;
    });
  }

  @override
  void dispose() {
    _settling?.cancel();
    widget.thumbs
      .._shown.remove(this)
      .._waiting.remove(this);
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.schedule.look.size;
    return SizedBox(
      width: widget.width,
      height: widget.width * size.height / size.width,
      child: switch (_image) {
        final image? => RawImage(image: image, fit: BoxFit.fill),
        null => ColoredBox(
          color: Color(widget.schedule.look.design.colors.paper),
        ),
      },
    );
  }
}

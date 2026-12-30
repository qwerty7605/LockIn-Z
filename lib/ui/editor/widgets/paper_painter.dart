import 'dart:ui';

import 'package:flutter/rendering.dart';

import 'package:flutter/foundation.dart';

import '../../../domain/models/notebook_page.dart';
import '../ink/text_layer_painter.dart';
import '../view_models/editor_view_model.dart';
import 'paper_ruling.dart';
import 'planner_print.dart';

/// Rules a page of [pageSize], in PDF points, with [paper]'s lines or dots.
class PaperPainter extends CustomPainter {
  const PaperPainter(this.paper, {required this.pageSize});

  final PagePaper paper;
  final Size pageSize;

  @override
  void paint(Canvas canvas, Size size) {
    final ruling = paperRuling(paper, pageSize);
    final template = paper.template;
    if (ruling.isEmpty && template == null) return;
    canvas
      ..save()
      ..scale(size.width / pageSize.width);
    _drawMarks(canvas, ruling);
    if (template != null) {
      canvas.drawPicture(_plannerPicture(template, pageSize));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PaperPainter oldDelegate) =>
      oldDelegate.paper != paper || oldDelegate.pageSize != pageSize;
}

void _drawMarks(Canvas canvas, List<RulingMarks> ruling) {
  for (final marks in ruling) {
    canvas.drawPoints(
      marks.areDots ? PointMode.points : PointMode.lines,
      marks.points,
      Paint()
        ..color = marks.color
        ..strokeWidth = marks.width
        ..strokeCap = marks.areDots ? StrokeCap.round : StrokeCap.butt,
    );
  }
}

/// Planner pages drawn once, as laying out their many words is slow. The
/// most recent ones are kept, which covers the pages in view.
final _plannerPictures = <(PlannerTemplate, Size), Picture>{};
const _keptPlannerPictures = 24;

Picture _plannerPicture(PlannerTemplate template, Size pageSize) {
  final key = (template, pageSize);
  final kept = _plannerPictures.remove(key);
  if (kept != null) return _plannerPictures[key] = kept;
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  final print = plannerPrint(template, pageSize);
  _drawMarks(canvas, print.marks);
  for (final label in print.labels) {
    paintText(canvas, label);
  }
  final picture = recorder.endRecording();
  _plannerPictures[key] = picture;
  if (_plannerPictures.length > _keptPlannerPictures) {
    final oldest = _plannerPictures.keys.first;
    _plannerPictures.remove(oldest)!.dispose();
  }
  return picture;
}

/// A planner page's entries and study time, which change with the planner.
class PlannerEntriesPainter extends CustomPainter {
  PlannerEntriesPainter(this.template, this.fill, {required this.pageSize})
    : super(repaint: fill);

  final PlannerTemplate template;
  final ValueListenable<PlannerFill> fill;
  final Size pageSize;

  @override
  void paint(Canvas canvas, Size size) {
    final entries = plannerEntries(
      template,
      pageSize,
      fill.value.items,
      fill.value.focusLog,
      subjectLog: fill.value.subjectLog,
      subjects: fill.value.subjects,
    );
    if (entries.isEmpty) return;
    canvas
      ..save()
      ..scale(size.width / pageSize.width);
    for (final entry in entries) {
      paintText(canvas, entry);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PlannerEntriesPainter oldDelegate) =>
      oldDelegate.template != template ||
      oldDelegate.fill != fill ||
      oldDelegate.pageSize != pageSize;
}

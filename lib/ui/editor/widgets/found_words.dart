import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../ink/found_words_painter.dart';
import '../view_models/find_view_model.dart';
import '../view_models/page_ink.dart';

/// Marks what [finder] found on [page], over all that's on it.
class FoundWords extends StatefulWidget {
  const FoundWords({
    super.key,
    required this.finder,
    required this.page,
    required this.onDark,
  });

  final FindViewModel finder;
  final PageInk page;

  /// Whether the paper is dark.
  final bool onDark;

  @override
  State<FoundWords> createState() => _FoundWordsState();
}

class _FoundWordsState extends State<FoundWords> {
  late ValueListenable<FoundOnPage> _found;

  @override
  void initState() {
    super.initState();
    _found = widget.finder.startMarking(widget.page);
  }

  @override
  void didUpdateWidget(FoundWords oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.finder == widget.finder && oldWidget.page == widget.page) {
      return;
    }
    oldWidget.finder.stopMarking(_found);
    _found = widget.finder.startMarking(widget.page);
  }

  @override
  void dispose() {
    widget.finder.stopMarking(_found);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: FoundWordsPainter(
          _found,
          pageWidth: widget.page.width,
          onDark: widget.onDark,
        ),
      ),
    ),
  );
}

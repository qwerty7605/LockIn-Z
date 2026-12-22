import 'package:material_ui/material_ui.dart';

import '../view_models/editor_view_model.dart';
import '../view_models/page_ink.dart';

/// Has what's on [page] read, and kept, for as long as [child] shows it.
/// Says so over it if it can't be read.
class ShownPage extends StatefulWidget {
  const ShownPage({
    super.key,
    required this.viewModel,
    required this.page,
    required this.child,
  });

  final EditorViewModel viewModel;
  final PageInk page;
  final Widget child;

  @override
  State<ShownPage> createState() => _ShownPageState();
}

class _ShownPageState extends State<ShownPage> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.startShowing(widget.page);
  }

  @override
  void didUpdateWidget(ShownPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page == widget.page) return;
    widget.viewModel.startShowing(widget.page);
    oldWidget.viewModel.stopShowing(oldWidget.page);
  }

  @override
  void dispose() {
    widget.viewModel.stopShowing(widget.page);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ValueListenableBuilder(
      valueListenable: widget.page.unreadable,
      child: widget.child,
      builder: (context, unreadable, child) => Stack(
        fit: StackFit.passthrough,
        children: [
          child!,
          if (unreadable)
            Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    color: colors.errorContainer,
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      "Couldn't read what's on this page.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.onErrorContainer),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

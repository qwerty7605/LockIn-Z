import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/layout/window_size.dart';
import '../view_models/editor_view_model.dart';
import 'page_canvas.dart';

/// Where the user writes: a page of the open notebook on a desk background.
/// Phones give the page nearly the whole screen; tablets leave a wider margin.
class EditorScreen extends StatelessWidget {
  const EditorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<EditorViewModel>();
    final notebook = viewModel.notebook;
    final isPhone = WindowSize.of(context) == WindowSize.compact;

    final Widget body;
    if (viewModel.isLoading) {
      // Loading from the local database takes a moment at most, so show
      // nothing rather than a spinner that would only flash.
      body = const SizedBox.shrink();
    } else if (viewModel.hasError) {
      body = const Center(child: Text("Couldn't open this notebook."));
    } else if (notebook == null) {
      body = const Center(child: Text('This notebook no longer exists.'));
    } else {
      body = SafeArea(top: false, child: PageCanvas(margin: isPhone ? 12 : 32));
    }

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      appBar: AppBar(title: Text(notebook?.title ?? '')),
      body: body,
    );
  }
}

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../view_models/picture_view_model.dart';

/// The page a picture is changed on: Cancel, Reset and Done above it, and
/// [child] once the picture is open.
class PicturePage extends StatelessWidget {
  const PicturePage({
    super.key,
    required this.title,
    required this.viewModel,
    required this.onDone,
    required this.child,
  });

  final String title;
  final PictureViewModel viewModel;

  /// Closes the page with what the user made of the picture.
  final VoidCallback onDone;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isOpen = viewModel.picture != null;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Cancel',
          icon: const Icon(LucideIcons.x),
          onPressed: () => Navigator.pop(context),
        ),
        // Smaller rather than cut off beside the buttons on a phone.
        title: FittedBox(fit: BoxFit.scaleDown, child: Text(title)),
        actions: [
          TextButton(
            onPressed: isOpen && viewModel.canReset ? viewModel.reset : null,
            child: const Text('Reset'),
          ),
          TextButton(
            onPressed: isOpen ? onDone : null,
            child: const Text('Done'),
          ),
        ],
      ),
      body: isOpen
          ? child
          : Center(
              child: viewModel.failed
                  ? const Text("Couldn't open the picture.")
                  : const CircularProgressIndicator(),
            ),
    );
  }
}

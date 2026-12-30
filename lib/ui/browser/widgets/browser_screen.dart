import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../view_models/browser_view_model.dart';
import 'browser_view.dart';

/// Web search over the notes, on phones, where there's no room beside them.
/// Back goes back on the website first. Its [BrowserViewModel] is provided
/// above it, and outlives it, so the website is still there when it's
/// opened again.
class BrowserScreen extends StatelessWidget {
  const BrowserScreen({
    super.key,
    required this.onPicture,
    required this.onText,
    required this.onFloat,
  });

  final Future<void> Function(WebPicture picture) onPicture;
  final void Function(String text, {required bool cut}) onText;

  /// Called once it's closed, to show it in a small window instead.
  final VoidCallback onFloat;

  @override
  Widget build(BuildContext context) {
    final canGoBack = context.select<BrowserViewModel, bool>(
      (browser) => browser.canGoBack,
    );
    return PopScope(
      canPop: !canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.read<BrowserViewModel>().goBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: BrowserView(
            onPicture: onPicture,
            onText: onText,
            onFloat: () {
              Navigator.pop(context);
              onFloat();
            },
            onClose: () => Navigator.pop(context),
          ),
        ),
      ),
    );
  }
}

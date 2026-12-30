import 'package:material_ui/material_ui.dart';

import 'ask.dart';

/// Asks before the form in [child] closes with something in it that isn't
/// saved, as [isChanged] tells: when the user goes back, taps beside it, pulls
/// its sheet down or taps Cancel, if that calls [Navigator.maybePop]. What
/// closes it with [Navigator.pop], as Save does, isn't asked about.
///
/// It goes inside the sheet or dialog, whose result is a [T].
class UnsavedForm<T> extends StatelessWidget {
  const UnsavedForm({super.key, required this.isChanged, required this.child});

  final bool Function() isChanged;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope<T>(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _close(context);
    },
    child: child,
  );

  Future<void> _close(BuildContext context) async {
    if (isChanged()) {
      final leave = await ask(
        context,
        title: 'Close without saving?',
        text: 'What you filled in here will be lost.',
        yes: "Don't save",
        no: 'Keep editing',
      );
      if (!leave || !context.mounted) return;
    }
    // Nothing else may be over it by now, such as what a reminder opened.
    if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.pop(context);
  }
}

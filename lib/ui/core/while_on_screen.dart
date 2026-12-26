import 'dart:async';

import 'package:flutter/widgets.dart';

/// Tells [onChanged] when [child] gets on the screen, and when it leaves it:
/// when it's gone, when something opens over it, or when the user goes to
/// another app.
class WhileOnScreen extends StatefulWidget {
  const WhileOnScreen({
    super.key,
    required this.onChanged,
    required this.child,
  });

  final ValueChanged<bool> onChanged;
  final Widget child;

  @override
  State<WhileOnScreen> createState() => _WhileOnScreenState();
}

class _WhileOnScreenState extends State<WhileOnScreen> {
  late final AppLifecycleListener _lifecycle;
  bool _isOnTop = false;
  bool _told = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: _look, onShow: _look);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isOnTop = ModalRoute.isCurrentOf(context) ?? true;
    _look();
  }

  void _look() => _tell(
    _isOnTop &&
        switch (WidgetsBinding.instance.lifecycleState) {
          AppLifecycleState.hidden ||
          AppLifecycleState.paused ||
          AppLifecycleState.detached => false,
          _ => true,
        },
  );

  void _tell(bool isOnScreen) {
    if (isOnScreen == _told) return;
    _told = isOnScreen;
    final onChanged = widget.onChanged;
    // Not while the screen is being put together, as it may change it.
    scheduleMicrotask(() => onChanged(isOnScreen));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _tell(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/layout/window_size.dart';
import '../view_models/app_lock_view_model.dart';

/// Shows [child], the whole app, or that it's locked. Under the lock the app
/// stays as it was, but it can't be seen, touched, read aloud or typed in.
class AppLockGate extends StatefulWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> {
  late final AppLockViewModel _viewModel = context.read();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _viewModel.addListener(_changed);
    _lifecycle = AppLifecycleListener(onResume: _viewModel.cameInFront);
    // When the app starts, it may have been in front since before this.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        unawaited(_viewModel.cameInFront());
      }
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _viewModel.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    setState(() {});
    if (_viewModel.isLocked) unawaited(_showLock());
    if (_viewModel.takeOpenedWithoutLock()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 10),
          content: Text(
            'LockIn Z opened without asking, as your ${deviceName(context)} '
            'has no screen lock anymore.',
          ),
        ),
      );
    }
  }

  /// Has the phone uncover the screen once the lock is on it.
  Future<void> _showLock() async {
    final frames = WidgetsBinding.instance;
    await frames.endOfFrame;
    // The first frame may still be on its way to the screen.
    await frames.endOfFrame;
    await _viewModel.shown();
  }

  @override
  Widget build(BuildContext context) {
    final isLocked = _viewModel.isLocked;
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: isLocked,
          child: TickerMode(
            enabled: !isLocked,
            child: ExcludeFocus(excluding: isLocked, child: widget.child),
          ),
        ),
        if (isLocked) const _LockScreen(),
      ],
    );
  }
}

/// Says that the app is locked, with a button to open it.
class _LockScreen extends StatelessWidget {
  const _LockScreen();

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AppLockViewModel>();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    // Not a Scaffold: messages of the app under the lock would show on it.
    return Material(
      color: colors.surface,
      child: Column(
        children: [
          // Has the phone's own clock and signs above be readable.
          AppBar(toolbarHeight: 0),
          Expanded(
            child: SafeArea(
              top: false,
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    children: [
                      Container(
                        width: 112,
                        height: 112,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.secondaryContainer,
                        ),
                        child: Icon(
                          LucideIcons.lock,
                          size: 48,
                          color: colors.onSecondaryContainer,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'LockIn Z is locked',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'It opens the way you unlock your '
                        '${deviceName(context)}.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        autofocus: true,
                        icon: const Icon(LucideIcons.lockOpen),
                        label: const Text('Unlock'),
                        onPressed: viewModel.isAsking ? null : viewModel.unlock,
                      ),
                    ],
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

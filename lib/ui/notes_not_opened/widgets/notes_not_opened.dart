import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/database/safe_upgrade.dart';
import '../../../data/repositories/problem_repository.dart';
import '../../../domain/models/app_look.dart';
import '../../core/themes/app_theme.dart';

/// Shown instead of the app when the notes can't be opened: that they're
/// still there, and what to do.
class NotesNotOpened extends StatefulWidget {
  const NotesNotOpened({
    super.key,
    required this.error,
    required this.stack,
    required this.problems,
    required this.onRetry,
  });

  final Object error;
  final StackTrace stack;
  final ProblemRepository problems;
  final Future<void> Function() onRetry;

  @override
  State<NotesNotOpened> createState() => _NotesNotOpenedState();
}

class _NotesNotOpenedState extends State<NotesNotOpened> {
  bool _isBusy = false;
  String? _message;

  /// Whether another version of the app was here last, and a newer one.
  bool get _isOlderApp => switch (widget.error) {
    DriftRemoteException(:final remoteCause) =>
      remoteCause is NewerNotesException,
    final error => error is NewerNotesException,
  };

  Future<void> _retry() async {
    setState(() {
      _isBusy = true;
      _message = null;
    });
    await widget.onRetry();
    if (mounted) setState(() => _isBusy = false);
  }

  Future<void> _write(BuildContext context) async {
    final size = MediaQuery.sizeOf(context);
    final screen = (
      width: size.width,
      height: size.height,
      wordSize: MediaQuery.textScalerOf(context).scale(1),
      isDark: Theme.of(context).brightness == Brightness.dark,
    );
    setState(() => _isBusy = true);
    var opened = false;
    try {
      final facts = await widget.problems.facts(screen);
      opened = await widget.problems.writeEmail(
        "My notes don't open.\n\n$facts",
        pictures: const [],
      );
    } catch (_) {
      // Said below.
    }
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      _message = opened ? null : "Couldn't open an email app.";
    });
  }

  @override
  void initState() {
    super.initState();
    widget.problems.note(widget.error, widget.stack, part: 'opening notes');
  }

  @override
  void didUpdateWidget(NotesNotOpened old) {
    super.didUpdateWidget(old);
    if (old.error != widget.error) {
      widget.problems.note(widget.error, widget.stack, part: 'opening notes');
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'LockIn Z',
    theme: AppTheme.light,
    darkTheme: AppTheme.of(const AppLook(), Brightness.dark),
    home: Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Builder(builder: _words),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _words(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          LucideIcons.notebookText,
          size: 48,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(height: 16),
        Text(
          _isOlderApp ? 'Please update LockIn Z' : "Your notes didn't open",
          style: theme.textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Text(
          _isOlderApp
              ? 'Your notes were last opened with a newer version of the '
                    "app, and this one can't read them. They're safe. "
                    'Install the newest version over this one.'
              : "They're still on this device. Close other apps, make sure "
                    "there's free space, then try again.",
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Text(
          "Don't uninstall the app or clear its data: that would delete "
          'your notes.',
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _isBusy ? null : _retry,
          child: const Text('Try again'),
        ),
        if (widget.problems.reportsTo != null && !_isOlderApp) ...[
          const SizedBox(height: 8),
          TextButton(
            onPressed: _isBusy ? null : () => _write(context),
            child: const Text('Report it by email'),
          ),
        ],
        if (_message case final message?) ...[
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
        ],
      ],
    );
  }
}

import 'package:material_ui/material_ui.dart';

/// Has going back, as with the phone's Back button, call [onBack] while
/// [child] shows, rather than leave the screen it's on: for what opens on a
/// screen without being one, such as a card. Of several, the one that
/// opened last goes first.
class BackCloses extends StatefulWidget {
  const BackCloses({super.key, required this.onBack, required this.child});

  /// Closes [child].
  final VoidCallback onBack;
  final Widget child;

  @override
  State<BackCloses> createState() => _BackClosesState();
}

class _BackClosesState extends State<BackCloses> {
  LocalHistoryEntry? _entry;

  @override
  void initState() {
    super.initState();
    // The screen can't be told while it's being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final entry = LocalHistoryEntry(
        onRemove: _removed,
        impliesAppBarDismissal: false,
      );
      _entry = entry;
      ModalRoute.of(context)?.addLocalHistoryEntry(entry);
    });
  }

  void _removed() {
    // Not when it goes because [child] does.
    if (_entry == null) return;
    _entry = null;
    widget.onBack();
  }

  @override
  void dispose() {
    final entry = _entry;
    _entry = null;
    entry?.remove();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

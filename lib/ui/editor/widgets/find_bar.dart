import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/scan_reading_progress.dart';
import '../../core/while_on_screen.dart';
import '../view_models/find_view_model.dart';

/// A bar to find words on a notebook's pages and step between the pages
/// that have them.
class FindBar extends StatefulWidget {
  const FindBar({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  State<FindBar> createState() => _FindBarState();
}

class _FindBarState extends State<FindBar> {
  final _focus = FocusNode(debugLabel: 'find');

  /// Long enough for the menu that opened it to close, as it gives the
  /// keyboard back to the pages when it does.
  static const _focusDelay = Duration(milliseconds: 350);

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(_focusDelay, () {
      if (mounted && !_focus.hasFocus) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<FindViewModel>();
    final theme = Theme.of(context);
    final current = viewModel.current;
    final String status;
    if (viewModel.query.trim().isEmpty) {
      status = '';
    } else if (viewModel.isReading && viewModel.matches.isEmpty) {
      status = 'Looking…';
    } else if (current == null) {
      status = 'Not found';
    } else {
      status = '${viewModel.index + 1} of ${viewModel.matches.length}';
    }
    final scans = viewModel.readingScans;
    final bar = Material(
      elevation: 3,
      color: theme.colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.search, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    focusNode: _focus,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      hintText: 'Find in this notebook',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                    ),
                    onChanged: viewModel.setQuery,
                    onSubmitted: (_) => viewModel.next(),
                  ),
                ),
                Text(status, style: theme.textTheme.labelMedium),
                IconButton(
                  tooltip: 'Previous match',
                  icon: const Icon(LucideIcons.chevronUp),
                  onPressed: viewModel.canStep ? viewModel.previous : null,
                ),
                IconButton(
                  tooltip: 'Next match',
                  icon: const Icon(LucideIcons.chevronDown),
                  onPressed: viewModel.canStep ? viewModel.next : null,
                ),
                IconButton(
                  tooltip: 'Close find',
                  icon: const Icon(LucideIcons.x),
                  onPressed: widget.onClose,
                ),
              ],
            ),
            if (current != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 0, 12, 8),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Page ${current.pageIndex + 1}: ',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      TextSpan(text: current.before),
                      TextSpan(
                        text: current.match,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          backgroundColor: theme.colorScheme.primaryContainer,
                        ),
                      ),
                      TextSpan(text: current.after),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              )
            else if (viewModel.handwritingUnread &&
                viewModel.query.trim().isNotEmpty &&
                !viewModel.isReading)
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 0, 12, 8),
                child: Text(
                  "Some handwriting isn't searched: download its language "
                  'under More options → Writing to text.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            if (scans != null &&
                scans.total > 0 &&
                viewModel.query.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 0, 12, 8),
                child: ScanReadingProgress(scans),
              ),
          ],
        ),
      ),
    );
    return WhileOnScreen(onChanged: viewModel.setShows, child: bar);
  }
}

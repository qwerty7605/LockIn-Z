import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../view_models/find_view_model.dart';

/// A bar to find words on a notebook's pages and step between the pages
/// that have them.
class FindBar extends StatelessWidget {
  const FindBar({super.key, required this.onClose});

  final VoidCallback onClose;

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
    return Material(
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
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      hintText: 'Find in this notebook',
                      border: InputBorder.none,
                    ),
                    onChanged: viewModel.setQuery,
                    onSubmitted: (_) => viewModel.next(),
                  ),
                ),
                Text(status, style: theme.textTheme.labelMedium),
                IconButton(
                  tooltip: 'Previous match',
                  icon: const Icon(LucideIcons.chevronUp),
                  onPressed: viewModel.matches.length > 1
                      ? viewModel.previous
                      : null,
                ),
                IconButton(
                  tooltip: 'Next match',
                  icon: const Icon(LucideIcons.chevronDown),
                  onPressed: viewModel.matches.length > 1
                      ? viewModel.next
                      : null,
                ),
                IconButton(
                  tooltip: 'Close find',
                  icon: const Icon(LucideIcons.x),
                  onPressed: onClose,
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
          ],
        ),
      ),
    );
  }
}

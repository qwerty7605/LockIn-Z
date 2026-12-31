import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/sheet.dart';

/// What a notebook can be shared as.
enum ShareAs {
  /// Anyone can open it.
  pdf('As a PDF', 'Anyone can open it or print it.', LucideIcons.fileText),

  /// A file only this app opens.
  notebook(
    'As a notebook',
    'To go on writing in it. They need LockIn Z to open it.',
    LucideIcons.notebookPen,
  ),

  /// Only the page in view, as a picture.
  page(
    'This page as an image',
    'A picture of the page you see, such as for a chat.',
    LucideIcons.image,
  );

  const ShareAs(this.label, this.about, this.icon);

  final String label;
  final String about;
  final IconData icon;
}

/// Asks what to share a notebook as. The same everywhere, but for its page in
/// view, which there's only one of with the notebook open: [hasPage].
Future<ShareAs?> askWhatToShare(BuildContext context, {bool hasPage = false}) =>
    showSheet<ShareAs>(
      context,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetTitle('Share this notebook'),
              for (final choice in ShareAs.values)
                if (hasPage || choice != ShareAs.page)
                  ListTile(
                    leading: Icon(choice.icon),
                    title: Text(choice.label),
                    subtitle: Text(choice.about),
                    onTap: () => Navigator.pop(context, choice),
                  ),
            ],
          ),
        ),
      ),
    );

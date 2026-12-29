import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/menu_in_parts.dart';
import '../../core/menu_label.dart';

/// A part of the ⋮ menu of a notebook, behind a line of its own.
enum EditorMenuPart {
  add('Add to page', LucideIcons.plus),
  pages('Pages', LucideIcons.files),
  writing('Writing and drawing', LucideIcons.penLine),
  share('Share', LucideIcons.share2);

  const EditorMenuPart(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// What the ⋮ menu of a notebook can do, in its order. New things go in a
/// part, unless they're opened as often as the study guide.
enum EditorMenuItem {
  study('Study guide', LucideIcons.graduationCap),
  studyTimer('Study timer', LucideIcons.timer),
  webSearch('Web search', LucideIcons.globe),
  bookmarks('Bookmarks', LucideIcons.bookmark),
  find('Find in notebook', LucideIcons.search),
  openAnother('Open another notebook', LucideIcons.columns2),
  showOther('Show the other notebook', LucideIcons.squareStack),
  swapSides('Swap places', LucideIcons.arrowLeftRight),
  turnSides('Put one above the other', LucideIcons.rows2),
  closeSide('Close this notebook', LucideIcons.x),

  takePhoto('Take a photo', LucideIcons.camera, EditorMenuPart.add),
  insertImage('Insert image', LucideIcons.imagePlus, EditorMenuPart.add),
  paste('Paste', LucideIcons.clipboardPaste, EditorMenuPart.add),
  stickers('Stickers', LucideIcons.sticker, EditorMenuPart.add),
  note('Add a sticky note', LucideIcons.stickyNote, EditorMenuPart.add),
  table('Add a table', LucideIcons.table, EditorMenuPart.add),
  link('Add a link', LucideIcons.link, EditorMenuPart.add),

  pages('All pages', LucideIcons.layoutGrid, EditorMenuPart.pages),
  addPage('Add page', LucideIcons.filePlus, EditorMenuPart.pages),
  scanPages('Scan pages', LucideIcons.scanText, EditorMenuPart.pages),
  pageDesigns('Page designs', LucideIcons.layoutTemplate, EditorMenuPart.pages),
  contents('Contents page', LucideIcons.tableOfContents, EditorMenuPart.pages),
  paper('Paper', LucideIcons.notebookText, EditorMenuPart.pages),
  twoPages(
    'Two pages side by side',
    LucideIcons.bookOpen,
    EditorMenuPart.pages,
  ),
  dayPages('Day pages', LucideIcons.calendarCog, EditorMenuPart.pages),
  ownTabs('Your tabs', LucideIcons.panelTop, EditorMenuPart.pages),
  deletePage('Delete page', LucideIcons.fileX, EditorMenuPart.pages),

  drawWithFinger(
    'Draw with finger',
    LucideIcons.pointer,
    EditorMenuPart.writing,
  ),
  autoText('Writing to text', LucideIcons.scanText, EditorMenuPart.writing),
  zoomBox('Zoom box', LucideIcons.scanSearch, EditorMenuPart.writing),
  ruler('Ruler', LucideIcons.ruler, EditorMenuPart.writing),
  laser('Laser pointer', LucideIcons.flashlight, EditorMenuPart.writing),
  drawingSettings(
    'Drawing settings',
    LucideIcons.settings2,
    EditorMenuPart.writing,
  ),
  toolBar('Toolbar', LucideIcons.toolCase, EditorMenuPart.writing),

  exportPdf('Export PDF', LucideIcons.fileDown, EditorMenuPart.share),
  sharePageImage(
    'Share page as image',
    LucideIcons.image,
    EditorMenuPart.share,
  ),

  calculator('Calculator', LucideIcons.calculator),
  readAloud('Read aloud', LucideIcons.volume2),
  recordings('Recordings', LucideIcons.audioLines),
  versions('Version history', LucideIcons.history),
  feedback('Send feedback', LucideIcons.messageSquareText);

  const EditorMenuItem(this.label, this.icon, [this.part]);

  final String label;
  final IconData icon;

  /// The part of the menu it's in, if any.
  final EditorMenuPart? part;
}

/// The ⋮ button of a notebook. Its menu has what's opened most, and the rest in
/// parts, so that it can be read at a glance.
class EditorMenu extends StatelessWidget {
  const EditorMenu({
    super.key,
    required this.isThere,
    required this.canPick,
    required this.isOn,
    required this.isStacked,
    required this.onPicked,
  });

  /// Whether an item is in the menu now.
  final bool Function(EditorMenuItem item) isThere;

  /// Whether it can be picked, or is gray.
  final bool Function(EditorMenuItem item) canPick;

  /// Whether it's on, or null if it isn't a switch.
  final bool? Function(EditorMenuItem item) isOn;

  /// Whether the two notebooks on the screen are one above the other.
  final bool isStacked;

  final ValueChanged<EditorMenuItem> onPicked;

  /// Below the parts.
  static const _last = [
    EditorMenuItem.calculator,
    EditorMenuItem.readAloud,
    EditorMenuItem.recordings,
    EditorMenuItem.versions,
    EditorMenuItem.feedback,
  ];

  @override
  Widget build(BuildContext context) => PopupMenuButton<EditorMenuItem>(
    tooltip: 'More options',
    constraints: MenuInParts.width,
    onSelected: onPicked,
    itemBuilder: (context) => [
      MenuInParts(
        lines: [
          for (final item in EditorMenuItem.values)
            if (item.part == null && !_last.contains(item)) ?_line(item),
          const PopupMenuDivider(),
          for (final part in EditorMenuPart.values) _part(part),
          const PopupMenuDivider(),
          for (final item in _last) ?_line(item),
        ],
      ),
    ],
  );

  MenuPart<EditorMenuItem> _part(EditorMenuPart part) {
    final items = [
      for (final item in EditorMenuItem.values)
        if (item.part == part && isThere(item)) item,
    ];
    return MenuPart(
      icon: part.icon,
      name: part.label,
      enabled: items.any(canPick),
      lines: [for (final item in items) ?_line(item)],
    );
  }

  PopupMenuItem<EditorMenuItem>? _line(EditorMenuItem item) {
    if (!isThere(item)) return null;
    final (icon, label) = switch (item) {
      EditorMenuItem.swapSides when isStacked => (
        LucideIcons.arrowUpDown,
        item.label,
      ),
      EditorMenuItem.turnSides when isStacked => (
        LucideIcons.columns2,
        'Put side by side',
      ),
      _ => (item.icon, item.label),
    };
    return PopupMenuItem(
      value: item,
      enabled: canPick(item),
      child: MenuLabel(icon, label, checked: isOn(item)),
    );
  }
}

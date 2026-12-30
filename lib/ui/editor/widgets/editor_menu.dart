import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/floating_pill.dart';
import '../../core/menu_in_parts.dart';
import '../../core/menu_label.dart';
import 'named_button.dart';

/// A part of what the menus of a notebook have.
enum EditorMenuPart {
  study('Study tools', LucideIcons.graduationCap),
  add('Add to page', LucideIcons.plus),
  share('Share', LucideIcons.share2),

  /// Not behind a line of the ⋮ menu: a tap on the page number opens it.
  pages('Pages', LucideIcons.files);

  const EditorMenuPart(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// What the menus of a notebook can do, in their order. Tools to write and
/// draw with aren't here: + on the toolbar has them. New things go in a part,
/// unless they're opened as often as the search.
enum EditorMenuItem {
  webSearch('Web search', LucideIcons.globe),
  bookmarks('Bookmarks', LucideIcons.bookmark),
  find('Find in notebook', LucideIcons.search),
  openAnother('Open another notebook', LucideIcons.columns2),
  showOther('Show the other notebook', LucideIcons.squareStack),
  swapSides('Swap places', LucideIcons.arrowLeftRight),
  turnSides('Put one above the other', LucideIcons.rows2),
  closeSide('Close this notebook', LucideIcons.x),

  study('Study guide', LucideIcons.graduationCap, EditorMenuPart.study),
  studyTimer('Study timer', LucideIcons.timer, EditorMenuPart.study),
  calculator('Calculator', LucideIcons.calculator, EditorMenuPart.study),
  readAloud('Read aloud', LucideIcons.volume2, EditorMenuPart.study),

  takePhoto('Take a photo', LucideIcons.camera, EditorMenuPart.add),
  insertImage('Insert image', LucideIcons.imagePlus, EditorMenuPart.add),
  paste('Paste', LucideIcons.clipboardPaste, EditorMenuPart.add),
  stickers('Stickers', LucideIcons.sticker, EditorMenuPart.add),
  note('Add a sticky note', LucideIcons.stickyNote, EditorMenuPart.add),
  table('Add a table', LucideIcons.table, EditorMenuPart.add),
  link('Add a link', LucideIcons.link, EditorMenuPart.add),

  exportPdf('Export PDF', LucideIcons.fileDown, EditorMenuPart.share),
  sharePageImage(
    'Share page as image',
    LucideIcons.image,
    EditorMenuPart.share,
  ),

  recordings('Recordings', LucideIcons.audioLines),
  versions('Version history', LucideIcons.history),
  feedback('Send feedback', LucideIcons.messageSquareText),

  pages('All pages', LucideIcons.layoutGrid, EditorMenuPart.pages),
  goToPage('Go to page', LucideIcons.fileDigit, EditorMenuPart.pages),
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
  deletePage('Delete page', LucideIcons.fileX, EditorMenuPart.pages);

  const EditorMenuItem(this.label, this.icon, [this.part]);

  final String label;
  final IconData icon;

  /// The part it's in, if any.
  final EditorMenuPart? part;
}

/// What a notebook's screen says about the things in its menus, and what it
/// does with the one picked.
class EditorMenuActions {
  const EditorMenuActions({
    required this.isThere,
    required this.canPick,
    required this.isOn,
    required this.isStacked,
    required this.onPicked,
  });

  /// Whether an item is in its menu now.
  final bool Function(EditorMenuItem item) isThere;

  /// Whether it can be picked, or is gray.
  final bool Function(EditorMenuItem item) canPick;

  /// Whether it's on, or null if it isn't a switch.
  final bool? Function(EditorMenuItem item) isOn;

  /// Whether the two notebooks on the screen are one above the other.
  final bool isStacked;

  final ValueChanged<EditorMenuItem> onPicked;

  /// The items there are now in [part], or in none.
  List<EditorMenuItem> _of(EditorMenuPart? part) => [
    for (final item in EditorMenuItem.values)
      if (item.part == part && isThere(item)) item,
  ];

  PopupMenuItem<EditorMenuItem> _line(EditorMenuItem item) {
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

/// The ⋮ button of a notebook. Its menu has what's opened most, and the rest in
/// parts, so that it can be read at a glance.
class EditorMenu extends StatelessWidget {
  const EditorMenu({super.key, required this.actions});

  final EditorMenuActions actions;

  /// Below the parts.
  static const _last = [
    EditorMenuItem.recordings,
    EditorMenuItem.versions,
    EditorMenuItem.feedback,
  ];

  @override
  Widget build(BuildContext context) => PopupMenuButton<EditorMenuItem>(
    tooltip: 'More options',
    icon: IconNames.shownIn(context)
        ? NamedIcon(name: 'More', icon: Icon(Icons.adaptive.more))
        : null,
    style: IconNames.shownIn(context) ? NamedButton.style : null,
    constraints: MenuInParts.width,
    onSelected: actions.onPicked,
    itemBuilder: (context) {
      final items = actions._of(null);
      return [
        MenuInParts(
          lines: [
            for (final item in items)
              if (!_last.contains(item)) actions._line(item),
            const PopupMenuDivider(),
            for (final part in EditorMenuPart.values)
              if (part != EditorMenuPart.pages) _part(part),
            const PopupMenuDivider(),
            for (final item in items)
              if (_last.contains(item)) actions._line(item),
          ],
        ),
      ];
    },
  );

  MenuPart<EditorMenuItem> _part(EditorMenuPart part) {
    final items = actions._of(part);
    return MenuPart(
      icon: part.icon,
      name: part.label,
      enabled: items.any(actions.canPick),
      lines: [for (final item in items) actions._line(item)],
    );
  }
}

/// The page in view and how many there are, over the pages. A tap opens the
/// menu with everything about pages.
class PageNumber extends StatelessWidget {
  const PageNumber({
    super.key,
    required this.page,
    required this.pageCount,
    required this.actions,
  });

  /// The one in view, counted from 1.
  final int page;
  final int pageCount;
  final EditorMenuActions actions;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      child: PopupMenuButton<EditorMenuItem>(
        tooltip: EditorMenuPart.pages.label,
        constraints: MenuInParts.width,
        position: PopupMenuPosition.under,
        onSelected: actions.onPicked,
        itemBuilder: (context) => [
          for (final item in actions._of(EditorMenuPart.pages))
            actions._line(item),
        ],
        child: Padding(
          padding: FloatingPill.touchArea,
          child: FloatingPill(
            text: '$page / $pageCount',
            spoken: 'Page $page of $pageCount',
            opensMenu: true,
          ),
        ),
      ),
    ),
  );
}

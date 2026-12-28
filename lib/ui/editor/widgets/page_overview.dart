import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/page_paper.dart';
import '../../core/layout/window_size.dart';
import '../ink/image_layer_painter.dart';
import '../ink/ink_layer_painter.dart';
import '../ink/text_layer_painter.dart';
import '../view_models/editor_view_model.dart';
import '../view_models/page_ink.dart';
import '../view_models/page_pictures.dart';
import 'paper_painter.dart';
import 'paper_ruling.dart';
import 'pdf_page_layer.dart';
import 'shown_page.dart';

/// Shows every page of the notebook small. Returns the index of the page
/// tapped, to show it, or null. With a [title], such as a question, the
/// pages can only be tapped, not moved or deleted.
Future<int?> showPageOverview(BuildContext context, {String? title}) {
  final viewModel = context.read<EditorViewModel>();
  return Navigator.of(context).push<int>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (context) => ChangeNotifierProvider.value(
        value: viewModel,
        child: PageOverview(title: title),
      ),
    ),
  );
}

/// Every page of the notebook, small: tap one to go there, hold and drag
/// one to move it, or pick some to delete.
class PageOverview extends StatefulWidget {
  const PageOverview({super.key, this.title});

  /// What tapping a page is for, if it isn't to go there.
  final String? title;

  @override
  State<PageOverview> createState() => _PageOverviewState();
}

class _PageOverviewState extends State<PageOverview> {
  /// The ids of the pages picked, while picking.
  Set<String>? _picked;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<EditorViewModel>();
    final pages = viewModel.pages;
    final picked = _picked;
    final isPhone = WindowSize.of(context) == WindowSize.compact;
    final canEdit =
        widget.title == null &&
        !viewModel.isLoading &&
        viewModel.notebook != null;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: picked == null ? 'Close' : 'Stop picking',
          icon: const Icon(LucideIcons.x),
          onPressed: picked == null
              ? () => Navigator.pop(context)
              : () => setState(() => _picked = null),
        ),
        title: Text(
          widget.title != null
              ? widget.title!
              : picked == null
              ? '${pages.length} ${pages.length == 1 ? 'page' : 'pages'}'
              : '${picked.length} picked',
        ),
        actions: [
          if (picked == null && canEdit && pages.length > 1)
            TextButton(
              onPressed: () => setState(() => _picked = {}),
              child: const Text('Pick pages'),
            ),
          if (picked != null) ...[
            TextButton(
              onPressed: () => setState(
                () => _picked = picked.length == pages.length
                    ? {}
                    : {for (final page in pages) page.pageId},
              ),
              child: Text(
                picked.length == pages.length ? 'Pick none' : 'Pick all',
              ),
            ),
            IconButton(
              tooltip: 'Delete picked pages',
              icon: const Icon(LucideIcons.trash2),
              onPressed: picked.isEmpty || picked.length == pages.length
                  ? null
                  : () => _deletePicked(viewModel, picked),
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          if (canEdit && picked == null && pages.length > 1)
            Padding(
              padding: EdgeInsets.fromLTRB(
                sideMargin(context),
                4,
                sideMargin(context),
                0,
              ),
              child: Text(
                'Tap a page to go there. Hold one and drag it to move it.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          Expanded(
            child: GridView.builder(
              padding:
                  EdgeInsets.all(sideMargin(context)) +
                  MediaQuery.paddingOf(context).copyWith(top: 0),
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: isPhone ? 160 : 220,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: 0.62,
              ),
              itemCount: pages.length,
              itemBuilder: (context, index) => _PageTile(
                key: ValueKey(pages[index].pageId),
                index: index,
                page: pages[index],
                viewModel: viewModel,
                isViewed: index == viewModel.currentPage,
                canMove: canEdit && picked == null && pages.length > 1,
                picked: picked?.contains(pages[index].pageId),
                onTap: () {
                  if (picked == null) {
                    Navigator.pop(context, index);
                    return;
                  }
                  final id = pages[index].pageId;
                  setState(
                    () => picked.contains(id)
                        ? picked.remove(id)
                        : picked.add(id),
                  );
                },
                onMove: (from) => viewModel.movePage(from, index),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deletePicked(
    EditorViewModel viewModel,
    Set<String> picked,
  ) async {
    final count = picked.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(count == 1 ? 'Delete 1 page?' : 'Delete $count pages?'),
        content: const Text(
          'Everything on them will be deleted. Version history can still '
          'bring back an earlier copy of the notebook.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false) || !mounted) return;
    viewModel.deletePages(
      viewModel.pages.where((page) => picked.contains(page.pageId)),
    );
    setState(() => _picked = null);
  }
}

class _PageTile extends StatelessWidget {
  const _PageTile({
    super.key,
    required this.index,
    required this.page,
    required this.viewModel,
    required this.isViewed,
    required this.canMove,
    required this.picked,
    required this.onTap,
    required this.onMove,
  });

  final int index;
  final PageInk page;
  final EditorViewModel viewModel;
  final bool isViewed;
  final bool canMove;

  /// Whether it's picked, while picking; null otherwise.
  final bool? picked;
  final VoidCallback onTap;

  /// Moves the page at the index given here.
  final ValueChanged<int> onMove;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final thumbnail = ShownPage(
      viewModel: viewModel,
      page: page,
      child: PageThumbnail(page: page, pictures: viewModel.pictures),
    );
    final picked = this.picked;
    Widget tile(bool dropHere) => Column(
      children: [
        Expanded(
          child: Center(
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(
                  width: 3,
                  color: dropHere || (picked ?? isViewed)
                      ? colors.primary
                      : Colors.transparent,
                ),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Stack(
                children: [
                  thumbnail,
                  if (picked != null)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Icon(
                        picked ? LucideIcons.circleCheck : LucideIcons.circle,
                        color: colors.primary,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text('${index + 1}', style: Theme.of(context).textTheme.labelLarge),
      ],
    );
    final tappable = Semantics(
      button: true,
      selected: picked ?? isViewed,
      label: 'Page ${index + 1}',
      excludeSemantics: true,
      child: InkWell(onTap: onTap, child: tile(false)),
    );
    if (!canMove) return tappable;
    return DragTarget<int>(
      onWillAcceptWithDetails: (details) => details.data != index,
      onAcceptWithDetails: (details) => onMove(details.data),
      builder: (context, candidates, rejected) => LongPressDraggable<int>(
        data: index,
        feedback: SizedBox(
          width: 120,
          child: Opacity(opacity: 0.85, child: thumbnail),
        ),
        childWhenDragging: Opacity(opacity: 0.3, child: tile(false)),
        child: candidates.isEmpty ? tappable : tile(true),
      ),
    );
  }
}

/// A small, still picture of a page: its paper, PDF page, images, text and
/// ink.
class PageThumbnail extends StatelessWidget {
  const PageThumbnail({super.key, required this.page, required this.pictures});

  final PageInk page;
  final PagePictures pictures;

  @override
  Widget build(BuildContext context) {
    final paperColor = page.pdf == null ? page.paper.color : PagePaper.white;
    return AspectRatio(
      aspectRatio: page.width / page.height,
      child: IgnorePointer(
        child: Material(
          color: Color(paperColor),
          elevation: 1,
          clipBehavior: Clip.hardEdge,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (page.pdfPage case final pdfPage?) PdfPageLayer(page: pdfPage),
              CustomPaint(
                painter: PaperPainter(
                  page.paper,
                  pageSize: Size(page.width, page.height),
                ),
              ),
              CustomPaint(
                painter: ImageLayerPainter(
                  images: page.images,
                  selection: page.selection,
                  pictures: pictures,
                  pageWidth: page.width,
                ),
              ),
              CustomPaint(
                painter: TextLayerPainter(
                  texts: page.texts,
                  selection: page.selection,
                  pageWidth: page.width,
                ),
              ),
              CustomPaint(
                painter: InkLayerPainter(
                  page.strokes,
                  shownThrough: page.shownThrough,
                  onDark: isDarkPaper(paperColor),
                  pageWidth: page.width,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

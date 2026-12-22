import 'package:material_ui/material_ui.dart';

import '../../../domain/models/notebook.dart';
import '../../../domain/models/notebook_start.dart';
import '../../../domain/models/page_design.dart';
import '../../editor/widgets/design_picture.dart';
import '../../editor/widgets/paper_painter.dart';
import '../../editor/widgets/paper_sheet.dart';

/// What the New notebook sheet gives back: the notebook's name, and how its
/// pages start.
typedef NewNotebook = ({String name, NotebookStart start});

/// Asks for a new notebook's name, and its pages' paper, size and way up,
/// or which of [designs] its first page is made from, read with
/// [loadDesign], beginning with [start]. Returns null if the user cancels.
Future<NewNotebook?> showNewNotebookSheet(
  BuildContext context, {
  required NotebookStart start,
  List<PageDesign> designs = const [],
  Future<PageDesignContent> Function(String id)? loadDesign,
}) => showModalBottomSheet<NewNotebook>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => _NewNotebookSheet(
    start: start,
    designs: loadDesign == null ? const [] : designs,
    loadDesign: loadDesign ?? (_) async => const PageDesignContent(),
  ),
);

/// Names for the page sizes, and how big each is.
extension PageSizeLabels on PageSize {
  String get label => switch (this) {
    PageSize.a4 => 'A4',
    PageSize.letter => 'Letter',
    PageSize.long => 'Long bond',
    PageSize.a5 => 'A5',
    PageSize.b5 => 'B5',
    PageSize.square => 'Square',
    PageSize.phone => 'Phone',
  };

  String get measure => switch (this) {
    PageSize.a4 => '21 × 29.7 cm, the usual size in most countries',
    PageSize.letter => '8.5 × 11 in, "short" bond paper',
    PageSize.long => '8.5 × 13 in, "long" bond paper',
    PageSize.a5 => '14.8 × 21 cm, half of A4',
    PageSize.b5 => '17.6 × 25 cm, a school notebook',
    PageSize.square => '21 × 21 cm',
    PageSize.phone => 'Long and narrow, to fill a phone held upright',
  };
}

class _NewNotebookSheet extends StatefulWidget {
  const _NewNotebookSheet({
    required this.start,
    required this.designs,
    required this.loadDesign,
  });

  final NotebookStart start;
  final List<PageDesign> designs;
  final Future<PageDesignContent> Function(String id) loadDesign;

  @override
  State<_NewNotebookSheet> createState() => _NewNotebookSheetState();
}

class _NewNotebookSheetState extends State<_NewNotebookSheet> {
  // Without a design that was deleted.
  late NotebookStart _start = widget.start.withDesign(
    _designWith(widget.start.design)?.id,
  );
  final _name = TextEditingController();

  PageDesign? _designWith(String? id) =>
      widget.designs.where((design) => design.id == id).firstOrNull;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _create() =>
      Navigator.pop<NewNotebook>(context, (name: _name.text, start: _start));

  @override
  Widget build(BuildContext context) {
    final texts = Theme.of(context).textTheme;
    final square = _start.size == PageSize.square;
    final design = _designWith(_start.design);
    return Padding(
      // Above the keyboard while the name is typed.
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('New notebook', style: texts.titleLarge),
          const SizedBox(height: 8),
          TextField(
            controller: _name,
            maxLength: 100,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Name',
              hintText: Notebook.defaultTitle,
            ),
            onSubmitted: (_) => _create(),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.designs.isNotEmpty) ...[
                    Text('Start with', style: texts.labelLarge),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('A plain page'),
                          selected: design == null,
                          onSelected: (_) =>
                              setState(() => _start = _start.withDesign(null)),
                        ),
                        for (final design in widget.designs)
                          ChoiceChip(
                            label: Text(design.name),
                            selected: design.id == _start.design,
                            onSelected: (_) => setState(
                              () => _start = _start.withDesign(design.id),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (design != null)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 110,
                          height: 150,
                          child: Center(
                            child: DesignPicture(
                              design: design,
                              load: widget.loadDesign,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            'The first page is a copy of "${design.name}". '
                            'Pages you add after it get its paper and size, '
                            'empty.',
                            style: texts.bodyMedium,
                          ),
                        ),
                      ],
                    )
                  else ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _PagePicture(start: _start),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Page size', style: texts.labelLarge),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 8,
                                children: [
                                  for (final size in PageSize.values)
                                    ChoiceChip(
                                      label: Text(size.label),
                                      selected: size == _start.size,
                                      onSelected: (_) => setState(
                                        () => _start = _start.copyWith(
                                          size: size,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(_start.size.measure, style: texts.bodySmall),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('On its side'),
                      subtitle: const Text('Wider than it is tall'),
                      value: _start.sideways && !square,
                      onChanged: square
                          ? null
                          : (value) => setState(
                              () => _start = _start.copyWith(sideways: value),
                            ),
                    ),
                    Text('Paper', style: texts.labelLarge),
                    const SizedBox(height: 8),
                    // The lines as big as they'll be, which the small picture
                    // is too small to show.
                    PaperStrip(paper: _start.paper, pageWidth: _start.width),
                    const SizedBox(height: 12),
                    PaperChoices(
                      paper: _start.paper,
                      onChanged: (paper) => setState(
                        () => _start = _start.copyWith(paper: paper),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: 12),
            child: OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: 8,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                FilledButton(onPressed: _create, child: const Text('Create')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A small picture of the first page, as [start] makes it.
class _PagePicture extends StatelessWidget {
  const _PagePicture({required this.start});

  final NotebookStart start;

  @override
  Widget build(BuildContext context) {
    final size = Size(start.width, start.height);
    return ExcludeSemantics(
      child: SizedBox(
        width: 110,
        height: 150,
        child: Center(
          child: AspectRatio(
            aspectRatio: size.aspectRatio,
            child: Container(
              clipBehavior: Clip.antiAlias,
              foregroundDecoration: BoxDecoration(
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                borderRadius: BorderRadius.circular(4),
              ),
              decoration: BoxDecoration(
                color: Color(start.paper.color),
                borderRadius: BorderRadius.circular(4),
              ),
              child: CustomPaint(
                painter: PaperPainter(start.paper, pageSize: size),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

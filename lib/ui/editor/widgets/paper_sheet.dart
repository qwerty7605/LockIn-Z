import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/color_palettes.dart';
import '../../../domain/models/page_paper.dart';
import '../../core/even.dart';
import '../view_models/editor_view_model.dart';
import 'color_picker.dart';
import 'paper_painter.dart';
import 'paper_ruling.dart';

/// Lets the user change the paper of the page being viewed, or of every
/// page: its lines, how far apart they are, and its colors.
Future<void> showPaperSheet(BuildContext context, EditorViewModel viewModel) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _PaperSheet(viewModel: viewModel),
    );

/// Paper colors, the common ones first.
const _paperColors = [
  NamedColor('White', PagePaper.white),
  NamedColor('Cream', 0xFFFFF8E7),
  NamedColor('Legal pad yellow', 0xFFFFF5B8),
  NamedColor('Kraft', 0xFFE3CDA8),
  NamedColor('Blush', 0xFFFDE7EC),
  NamedColor('Mint', 0xFFE3F4E8),
  NamedColor('Sky', 0xFFE3F0FB),
  NamedColor('Lavender', 0xFFEDE7F6),
  NamedColor('Light gray', 0xFFEEEEEE),
  NamedColor('Chalkboard', 0xFF2F4F43),
  NamedColor('Navy', 0xFF1F2A44),
  NamedColor('Dark gray', 0xFF2B2B2E),
  NamedColor('Black', 0xFF000000),
];

const _lineColors = [
  NamedColor('Blue', 0xFF9DB8D9),
  NamedColor('Gray', 0xFFBDBDBD),
  NamedColor('Dark gray', 0xFF757575),
  NamedColor('Green', 0xFFA5CDA8),
  NamedColor('Red', 0xFFE7A6A3),
  NamedColor('Purple', 0xFFC3B1DE),
  NamedColor('Brown', 0xFFC9AE8C),
];

/// Usual spaces between lines, in millimeters.
const _linedSpacings = [
  (name: 'Narrow', mm: 6.5),
  (name: 'College', mm: 7.0),
  (name: 'Wide', mm: 8.5),
  (name: 'Extra wide', mm: 11.0),
];

/// Usual staff sizes.
const _staffSpacings = [
  (name: 'Small', mm: 2.0),
  (name: 'Standard', mm: 2.5),
  (name: 'Large', mm: 3.5),
];

/// Usual heights of writing on handwriting paper.
const _handwritingSpacings = [
  (name: 'Small', mm: 7.0),
  (name: 'Medium', mm: 10.0),
  (name: 'Large', mm: 14.0),
];

/// Usual sizes of squares, and spaces between dots.
const _gridSpacings = [
  (name: 'Small', mm: 4.0),
  (name: 'Standard', mm: 5.0),
  (name: 'Large', mm: 7.0),
  (name: 'Extra large', mm: 10.0),
];

class _PaperSheet extends StatefulWidget {
  const _PaperSheet({required this.viewModel});

  final EditorViewModel viewModel;

  @override
  State<_PaperSheet> createState() => _PaperSheetState();
}

class _PaperSheetState extends State<_PaperSheet> {
  late PagePaper _paper = widget.viewModel.paper;

  Future<int?> _pickColor(int initial) => showColorPicker(
    context,
    viewModel: widget.viewModel,
    initial: initial,
    forPaper: true,
  );

  Future<void> _pickPaperColor() async {
    final color = await _pickColor(_paper.color);
    if (color != null && mounted) {
      setState(() => _paper = _paper.withColor(color));
    }
  }

  Future<void> _pickLineColor() async {
    final color = await _pickColor(_paper.lineColor ?? _lineColors.first.value);
    if (color != null && mounted) {
      setState(() => _paper = _paper.withLineColor(color));
    }
  }

  void _use({required bool everyPage}) {
    widget.viewModel.setPaper(_paper, everyPage: everyPage);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final page = viewModel.pages[viewModel.currentPage];
    // From a PDF's page, which has no paper color to pick, this would turn
    // the others white.
    final forAll = viewModel.pages.length > 1 && page.pdf == null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Paper', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          // A strip of a planner page would squash its printing; show only
          // the paper.
          PaperStrip(paper: _paper.withoutTemplate, pageWidth: page.width),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 12, bottom: 8),
              child: PaperChoices(
                paper: _paper,
                onChanged: (paper) => setState(() => _paper = paper),
                paperColor: page.pdf == null,
                onOtherPaperColor: _pickPaperColor,
                onOtherLineColor: _pickLineColor,
              ),
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: 12),
            child: OverflowBar(
              alignment: MainAxisAlignment.end,
              overflowAlignment: OverflowBarAlignment.end,
              spacing: 8,
              children: [
                if (forAll)
                  TextButton(
                    onPressed: () => _use(everyPage: true),
                    child: const Text('Use on all pages'),
                  ),
                FilledButton(
                  onPressed: () => _use(everyPage: false),
                  child: const Text('Use on this page'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The choices of a page's paper: its lines, how far apart they are, and
/// its colors.
class PaperChoices extends StatelessWidget {
  const PaperChoices({
    super.key,
    required this.paper,
    required this.onChanged,
    this.paperColor = true,
    this.onOtherPaperColor,
    this.onOtherLineColor,
  });

  final PagePaper paper;
  final ValueChanged<PagePaper> onChanged;

  /// Whether the paper's color can be picked: not on a PDF's page.
  final bool paperColor;

  /// Called to pick a color other than those shown; null to offer none.
  final VoidCallback? onOtherPaperColor;
  final VoidCallback? onOtherLineColor;

  @override
  Widget build(BuildContext context) {
    final style = paper.style;
    final ruled = style != PaperStyle.blank;
    final lined = switch (style) {
      PaperStyle.lined ||
      PaperStyle.cornell ||
      PaperStyle.checklist ||
      PaperStyle.handwriting ||
      PaperStyle.twoColumns ||
      PaperStyle.calligraphy => true,
      _ => false,
    };
    final presets = switch (style) {
      PaperStyle.music => _staffSpacings,
      PaperStyle.handwriting => _handwritingSpacings,
      _ when lined => _linedSpacings,
      _ => _gridSpacings,
    };
    final color = paper.color;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final choice in PaperStyle.values)
              ChoiceChip(
                label: Text(choice.label),
                selected: choice == style,
                onSelected: (_) {
                  if (choice != style) onChanged(paper.withStyle(choice));
                },
              ),
          ],
        ),
        if (ruled) ...[
          _Heading(
            '${switch (style) {
              PaperStyle.grid || PaperStyle.boldGrid => 'Size of squares',
              PaperStyle.dotted || PaperStyle.isometric => 'Space between dots',
              PaperStyle.hexagons => 'Size of hexagons',
              PaperStyle.music => 'Space between staff lines',
              PaperStyle.handwriting => 'Height of the writing',
              _ => 'Space between lines',
            }}: ${_mm(paper.spacingMm)}',
          ),
          Slider(
            value: paper.spacingMm,
            min: PagePaper.minSpacing,
            max: PagePaper.maxSpacing,
            // Half millimeters.
            divisions: ((PagePaper.maxSpacing - PagePaper.minSpacing) * 2)
                .round(),
            semanticFormatterCallback: _mm,
            onChanged: (value) => onChanged(paper.withSpacing(value)),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final (:name, :mm) in presets)
                ChoiceChip(
                  label: Text(name),
                  selected: paper.spacingMm == mm,
                  onSelected: (_) => onChanged(paper.withSpacing(mm)),
                ),
            ],
          ),
        ],
        if (paperColor) ...[
          const _Heading('Paper color'),
          _Colors(
            colors: _paperColors,
            selected: color,
            onPicked: (color) => onChanged(paper.withColor(color)),
            customLabel: 'Other paper color',
            onCustom: onOtherPaperColor,
          ),
          if (isDarkPaper(color))
            const Text(
              "Dark ink won't show on this paper. Pick white or another "
              'light color for your pen.',
            ),
        ],
        if (ruled) ...[
          _Heading(lined ? 'Line color' : 'Grid color'),
          _Colors(
            colors: _lineColors,
            selected: paper.lineColor,
            onAutomatic: () => onChanged(paper.withLineColor(null)),
            onPicked: (color) => onChanged(paper.withLineColor(color)),
            customLabel: 'Other line color',
            onCustom: onOtherLineColor,
          ),
        ],
      ],
    );
  }
}

String _mm(double value) {
  final text = value.toStringAsFixed(1);
  return '${text.endsWith('.0') ? value.round() : text} mm';
}

/// The top of a page with [paper], as wide as the sheet.
class PaperStrip extends StatelessWidget {
  const PaperStrip({super.key, required this.paper, required this.pageWidth});

  final PagePaper paper;
  final double pageWidth;

  @override
  Widget build(BuildContext context) {
    // Less on a phone on its side, to leave room for the choices.
    final height = MediaQuery.sizeOf(context).height < 500 ? 64.0 : 150.0;
    return ExcludeSemantics(
      child: Container(
        width: double.infinity,
        height: height,
        clipBehavior: Clip.antiAlias,
        foregroundDecoration: BoxDecoration(
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        decoration: BoxDecoration(
          color: Color(paper.color),
          borderRadius: BorderRadius.circular(8),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) => CustomPaint(
            painter: PaperPainter(
              paper,
              pageSize: Size(
                pageWidth,
                pageWidth * height / constraints.maxWidth,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 4),
    child: Text(text, style: Theme.of(context).textTheme.labelLarge),
  );
}

/// Colors to pick, and a button for any other. The one picked is marked; if
/// it isn't among them, it's shown after them.
class _Colors extends StatelessWidget {
  const _Colors({
    required this.colors,
    required this.selected,
    required this.onPicked,
    required this.customLabel,
    required this.onCustom,
    this.onAutomatic,
  });

  final List<NamedColor> colors;
  final int? selected;
  final ValueChanged<int> onPicked;
  final String customLabel;

  /// Picks a color other than those shown; null to offer none.
  final VoidCallback? onCustom;

  /// Called to let the app pick the color, which is what's selected if
  /// [selected] is null.
  final VoidCallback? onAutomatic;

  @override
  Widget build(BuildContext context) {
    final selected = this.selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (onAutomatic case final onAutomatic?)
          ChoiceChip(
            label: const Text('Automatic'),
            selected: selected == null,
            onSelected: (_) => onAutomatic(),
          ),
        // The paper's and the lines' stand in the same columns.
        EvenWrap(
          spacing: 0,
          runSpacing: 0,
          fullRows: true,
          children: [
            for (final named in colors)
              ColorSample(
                color: named.value,
                name: named.name,
                selected: named.value == selected,
                onTap: () => onPicked(named.value),
              ),
            if (selected != null &&
                colors.every((named) => named.value != selected))
              ColorSample(
                color: selected,
                selected: true,
                onTap: onCustom ?? () {},
              ),
            if (onCustom case final onCustom?)
              IconButton(
                tooltip: customLabel,
                // As big as the colors beside it.
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(44),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(LucideIcons.palette),
                onPressed: onCustom,
              ),
          ],
        ),
      ],
    );
  }
}

/// Names for the kinds of lines.
extension PaperStyleLabels on PaperStyle {
  String get label => switch (this) {
    PaperStyle.blank => 'Blank',
    PaperStyle.lined => 'Lined',
    PaperStyle.grid => 'Grid',
    PaperStyle.dotted => 'Dotted',
    PaperStyle.cornell => 'Cornell notes',
    PaperStyle.checklist => 'Checklist',
    PaperStyle.music => 'Music',
    PaperStyle.isometric => 'Triangle dots',
    PaperStyle.boldGrid => 'Bold grid',
    PaperStyle.hexagons => 'Hexagons',
    PaperStyle.handwriting => 'Handwriting',
    PaperStyle.twoColumns => 'Two columns',
    PaperStyle.calligraphy => 'Calligraphy',
  };
}

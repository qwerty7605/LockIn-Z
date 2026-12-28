import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/color_palettes.dart';
import '../../core/color_labels.dart';
import '../../core/even.dart';
import '../../core/layout/window_size.dart';
import '../view_models/editor_view_model.dart';
import '../../core/color_wheel.dart';

/// Opens the color picker, as a bottom sheet on phones and a dialog on
/// tablets, starting from [initial]. Returns the color picked as 32-bit
/// ARGB, or null if none was. Its eyedropper closes it and leaves the next
/// touch on a page to pick the color of the ink there. [forPaper], it has no
/// eyedropper, which picks a color to draw with, and opens on the wheel.
Future<int?> showColorPicker(
  BuildContext context, {
  required EditorViewModel viewModel,
  required int initial,
  bool forPaper = false,
}) {
  // The picker is outside the editor's provider, so it listens to the view
  // model directly.
  Widget picker(BuildContext context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) => ColorPicker(
      viewModel: viewModel,
      initial: initial,
      onPicked: (color) => Navigator.pop(context, color),
      onPickFromPage: forPaper
          ? null
          : () {
              Navigator.pop(context);
              viewModel.startPickingColor();
            },
    ),
  );
  if (WindowSize.of(context) == WindowSize.compact) {
    return showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: picker(context),
        ),
      ),
    );
  }
  return showDialog<int>(
    context: context,
    builder: (context) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: picker(context),
        ),
      ),
    ),
  );
}

/// Favorite and recent colors, the preset palettes, and a custom color from
/// a wheel or hex. Tapping a color picks it.
class ColorPicker extends StatefulWidget {
  const ColorPicker({
    super.key,
    required this.viewModel,
    required this.initial,
    required this.onPicked,
    required this.onPickFromPage,
  });

  final EditorViewModel viewModel;
  final int initial;
  final ValueChanged<int> onPicked;

  /// Called to pick a color from a page, or null to offer only colors here,
  /// the wheel first.
  final VoidCallback? onPickFromPage;

  @override
  State<ColorPicker> createState() => _ColorPickerState();
}

class _ColorPickerState extends State<ColorPicker> {
  /// The color shown at the top, which the star keeps: the color the picker
  /// opened with, or the custom color being made.
  late int _color = widget.initial;

  /// The custom color, kept apart from [_color] so turning the brightness
  /// down to black and back keeps its hue.
  late HSVColor _hsv = HSVColor.fromColor(Color(widget.initial));
  late final _hex = TextEditingController(
    text: formatHexColor(widget.initial).substring(1),
  );

  /// The palette shown: an index into [colorPalettes], or its length for
  /// the custom color.
  late int _tab = widget.onPickFromPage == null
      ? colorPalettes.length
      : _paletteOf(widget.initial);

  static int _paletteOf(int color) {
    final index = colorPalettes.indexWhere(
      (palette) => palette.colors.any((named) => named.value == color),
    );
    return index < 0 ? 0 : index;
  }

  bool get _custom => _tab == colorPalettes.length;

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _setHsv(HSVColor hsv) {
    setState(() {
      _hsv = hsv;
      _color = hsv.toColor().toARGB32();
    });
    _hex.text = formatHexColor(_color).substring(1);
  }

  void _setHex(String text) {
    final color = parseHexColor(text);
    if (color == null) return;
    setState(() {
      _color = color;
      _hsv = HSVColor.fromColor(Color(color));
    });
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final theme = Theme.of(context);
    final favorite = viewModel.favoriteColors.contains(_color);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ColorSample(color: _color, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                colorName(_color),
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (widget.onPickFromPage case final onPickFromPage?)
              IconButton(
                tooltip: 'Pick a color from the page',
                icon: const Icon(LucideIcons.pipette),
                onPressed: onPickFromPage,
              ),
            IconButton(
              tooltip: favorite ? 'Remove from favorites' : 'Add to favorites',
              icon: Icon(favorite ? Icons.star : Icons.star_border),
              onPressed: () => favorite
                  ? viewModel.removeFavoriteColor(_color)
                  : viewModel.addFavoriteColor(_color),
            ),
          ],
        ),
        if (viewModel.favoriteColors.isNotEmpty)
          _Section(
            title: 'Favorites · long-press to remove',
            children: [
              for (final color in viewModel.favoriteColors)
                ColorSample(
                  color: color,
                  selected: color == widget.initial,
                  onTap: () => widget.onPicked(color),
                  onLongPress: () => viewModel.removeFavoriteColor(color),
                ),
            ],
          ),
        if (viewModel.recentColors.isNotEmpty)
          _Section(
            title: 'Recent',
            children: [
              for (final color in viewModel.recentColors)
                ColorSample(
                  color: color,
                  selected: color == widget.initial,
                  onTap: () => widget.onPicked(color),
                ),
            ],
          ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (index, palette) in colorPalettes.indexed)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(palette.name),
                    selected: _tab == index,
                    onSelected: (_) => setState(() => _tab = index),
                  ),
                ),
              ChoiceChip(
                label: const Text('Custom'),
                selected: _custom,
                onSelected: (_) => setState(() => _tab = colorPalettes.length),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_custom)
          ..._customColor()
        else
          EvenWrap(
            spacing: 0,
            runSpacing: 0,
            fullRows: true,
            children: [
              for (final named in colorPalettes[_tab].colors)
                ColorSample(
                  color: named.value,
                  name: named.name,
                  selected: named.value == widget.initial,
                  onTap: () => widget.onPicked(named.value),
                ),
            ],
          ),
      ],
    );
  }

  List<Widget> _customColor() => [
    Center(
      child: ColorWheel(color: _hsv, onChanged: _setHsv),
    ),
    const SizedBox(height: 8),
    Row(
      children: [
        const Icon(LucideIcons.sun),
        Expanded(
          child: Slider(
            value: _hsv.value,
            onChanged: (value) => _setHsv(_hsv.withValue(value)),
            semanticFormatterCallback: (value) =>
                'Brightness ${(value * 100).round()}%',
          ),
        ),
      ],
    ),
    Row(
      children: [
        Expanded(
          child: TextField(
            controller: _hex,
            decoration: const InputDecoration(
              labelText: 'Hex',
              prefixText: '#',
              border: OutlineInputBorder(),
            ),
            maxLength: 6,
            buildCounter: (
              context, {
              required currentLength,
              required isFocused,
              required maxLength,
            }) => null,
            autocorrect: false,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F]')),
            ],
            onChanged: _setHex,
            onSubmitted: (_) => widget.onPicked(_color),
          ),
        ),
        const SizedBox(width: 12),
        FilledButton(
          onPressed: () => widget.onPicked(_color),
          child: const Text('Use color'),
        ),
      ],
    ),
  ];
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          EvenWrap(
            spacing: 0,
            runSpacing: 0,
            fullRows: true,
            children: children,
          ),
        ],
      ),
    );
  }
}

/// A round color sample. Shows its name as a tooltip, unless long-pressing
/// does something else.
class ColorSample extends StatelessWidget {
  const ColorSample({
    super.key,
    required this.color,
    this.name,
    this.size = 36,
    this.selected = false,
    this.onTap,
    this.onLongPress,
  });

  final int color;
  final String? name;
  final double size;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final fill = Color(color);
    final label = name ?? colorName(color);
    final sample = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: selected
          ? Icon(
              LucideIcons.check,
              size: 20,
              color:
                  ThemeData.estimateBrightnessForColor(fill) == Brightness.dark
                  ? Colors.white
                  : Colors.black,
            )
          : null,
    );
    if (onTap == null) return ExcludeSemantics(child: sample);
    final button = Semantics(
      button: true,
      selected: selected,
      label: label,
      onLongPressHint: onLongPress == null ? null : 'remove from favorites',
      excludeSemantics: true,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(padding: const EdgeInsets.all(4), child: sample),
      ),
    );
    return onLongPress == null
        ? Tooltip(message: label, excludeFromSemantics: true, child: button)
        : button;
  }
}

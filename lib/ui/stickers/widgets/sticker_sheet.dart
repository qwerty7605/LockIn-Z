import 'package:file_selector/file_selector.dart' show XFile, openFiles;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/sticker_repository.dart';
import '../../../domain/models/sticker.dart';
import '../../../domain/models/stroke.dart';
import '../../core/ask.dart';
import '../../core/picture_files.dart';
import '../../core/problem_text.dart';
import '../../core/readable_color.dart';
import '../../core/sheet.dart';
import '../sticker_packs.dart';
import '../view_models/stickers_view_model.dart';
import 'sticker_painter.dart';

/// Opens the sticker collection, and returns the sticker the user picks to
/// put on the page, if any.
Future<Sticker?> showStickerSheet(BuildContext context) {
  final height = MediaQuery.sizeOf(context).height;
  return showSheet<Sticker>(
    context,
    constraints: BoxConstraints(
      maxWidth: 640,
      // The page stays in sight, except on a phone on its side, which is
      // too short for both.
      maxHeight: height < 500 ? height : height * 9 / 16,
    ),
    builder: (context) => ChangeNotifierProvider(
      create: (context) => StickersViewModel(context.read<StickerRepository>()),
      child: const StickerSheet(),
    ),
  );
}

/// The sticker collection, newest first: tap one to put it on the page,
/// touch and hold one to delete it, or add pictures as stickers. The
/// stickers that come with the app are in packs beside it.
class StickerSheet extends StatefulWidget {
  const StickerSheet({super.key});

  @override
  State<StickerSheet> createState() => _StickerSheetState();
}

class _StickerSheetState extends State<StickerSheet> {
  /// What went wrong last, shown under the title: snack bars would be
  /// hidden behind the sheet.
  String? _problem;

  /// The pack picked, or null for the user's own stickers.
  StickerPack? _pack;

  /// Whether the user picked what's shown. Until then it's their own
  /// stickers, or a pack while they have none.
  bool _hasPicked = false;

  void _show(StickerPack? pack) => setState(() {
    _pack = pack;
    _hasPicked = true;
  });

  StickersViewModel get _viewModel => context.read<StickersViewModel>();

  void _say(String? problem) {
    if (mounted) setState(() => _problem = problem);
  }

  Future<void> _addPictures() async {
    final List<XFile> files;
    try {
      files = await openFiles(acceptedTypeGroups: const [pictureFiles]);
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      _say("Couldn't open the file picker.");
      return;
    }
    if (files.isEmpty || !mounted) return;
    await _add([for (final file in files) (path: file.path, name: file.name)]);
    // Where the new ones are.
    if (mounted) _show(null);
  }

  Future<void> _paste() async {
    final ({String path, String name})? file;
    try {
      file = await _viewModel.clipboardImage();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      _say("Couldn't paste the picture.");
      return;
    }
    if (!mounted) return;
    if (file == null) {
      _say('No picture to paste. Copy one first, then paste it.');
      return;
    }
    await _add([file]);
    if (mounted) _show(null);
  }

  Future<void> _add(List<({String path, String name})> files) async {
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    int failed;
    try {
      failed = await _viewModel.addPictures(
        files,
        pointsPerPixel: 1 / pixelRatio,
      );
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      failed = files.length;
    }
    _say(switch (failed) {
      0 => null,
      1 when files.length == 1 =>
        "Couldn't add the picture. It may be too big, or not a picture.",
      1 => "Couldn't add a picture. It may be too big, or not a picture.",
      _ =>
        "Couldn't add $failed pictures. They may be too big, or not "
            'pictures.',
    });
  }

  Future<void> _delete(Sticker sticker) async {
    final viewModel = _viewModel;
    final delete = await ask(
      context,
      title: 'Delete this sticker?',
      text: 'Copies of it already on pages stay.',
      yes: 'Delete',
    );
    if (!delete || !mounted) return;
    // Stays here, also without any left.
    _show(null);
    try {
      await viewModel.delete(sticker);
      _say(null);
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      _say("Couldn't delete the sticker.");
    }
  }

  void _report(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'stickers',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<StickersViewModel>();
    final stickers = viewModel.stickers;
    final shown = !_hasPicked && stickers != null && stickers.isEmpty
        ? StickerPack.all.first
        : _pack;
    // Nothing looks picked before it's known what's shown.
    final isKnown = _hasPicked || stickers != null || viewModel.failed;
    final theme = Theme.of(context);
    Widget note(String text, {Color? color}) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
      child: Text(
        text,
        style: theme.textTheme.bodyMedium?.copyWith(color: color),
      ),
    );
    Widget grid(int count, NullableIndexedWidgetBuilder tile) => SliverPadding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
      sliver: SliverGrid.builder(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 112,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
        ),
        itemCount: count,
        itemBuilder: tile,
      ),
    );
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text('Stickers', style: theme.textTheme.titleLarge),
                ),
                IconButton(
                  tooltip: 'Paste a picture',
                  icon: const Icon(LucideIcons.clipboardPaste),
                  onPressed: _paste,
                ),
                IconButton(
                  tooltip: 'Add pictures',
                  icon: const Icon(LucideIcons.imagePlus),
                  onPressed: _addPictures,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('My stickers'),
                  selected: isKnown && shown == null,
                  onSelected: (_) => _show(null),
                ),
                for (final pack in StickerPack.all)
                  ChoiceChip(
                    label: Text(pack.name),
                    selected: shown == pack,
                    onSelected: (_) => _show(pack),
                  ),
              ],
            ),
          ),
          Flexible(
            child: CustomScrollView(
              shrinkWrap: true,
              slivers: [
                if (_problem case final problem?)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                      child: ProblemText(problem, isPage: true),
                    ),
                  ),
                if (shown case final pack?) ...[
                  SliverToBoxAdapter(
                    child: note(
                      'Tap a sticker to put it on the page.',
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  grid(pack.stickers.length, (context, index) {
                    final (:name, :sticker) = pack.stickers[index];
                    return _StickerTile(
                      sticker: sticker,
                      label: name,
                      viewModel: viewModel,
                      onTap: () => Navigator.pop(context, sticker),
                    );
                  }),
                ] else if (viewModel.failed)
                  SliverToBoxAdapter(
                    child: note("Couldn't load your stickers."),
                  )
                else if (stickers == null)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  )
                else if (stickers.isEmpty)
                  SliverToBoxAdapter(
                    child: note(
                      'No stickers yet. Select ink or pictures on a page and '
                      'tap "Save as sticker", or add a picture with the '
                      'buttons above.',
                    ),
                  )
                else ...[
                  SliverToBoxAdapter(
                    child: note(
                      'Tap a sticker to put it on the page. Touch and hold '
                      'one to delete it.',
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  grid(stickers.length, (context, index) {
                    final sticker = stickers[index];
                    return _StickerTile(
                      sticker: sticker,
                      viewModel: viewModel,
                      onTap: () => Navigator.pop(context, sticker),
                      onLongPress: () => _delete(sticker),
                    );
                  }),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StickerTile extends StatelessWidget {
  const _StickerTile({
    required this.sticker,
    required this.viewModel,
    this.label = 'Sticker',
    required this.onTap,
    this.onLongPress,
  });

  final Sticker sticker;
  final String label;
  final StickersViewModel viewModel;
  final VoidCallback onTap;

  /// Deletes it; null for stickers that can't be deleted.
  final VoidCallback? onLongPress;

  /// What it's shown on, in the dark look too: stickers are made for paper,
  /// which is light in both.
  static const _paper = Color(0xFFE8E8E8);

  /// For one all in light ink, as for dark paper.
  static const _darkPaper = Color(0xFF353535);

  bool get _isForDarkPaper {
    bool isLight(int color) => contrastOf(Color(color), _paper) < 1.3;
    final pens = sticker.ink.where(
      // Only a tint, which shows best on light paper.
      (stroke) => switch (stroke.tool) {
        StrokeTool.highlighter || StrokeTool.highlighterLine => false,
        _ => true,
      },
    );
    return sticker.images.isEmpty &&
        (pens.isNotEmpty || sticker.texts.isNotEmpty) &&
        pens.every((stroke) => isLight(stroke.color)) &&
        sticker.texts.every(
          (text) => text.look?.fill == null && isLight(text.color),
        );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    onLongPressHint: onLongPress == null ? null : 'Delete',
    child: Material(
      color: _isForDarkPaper ? _darkPaper : _paper,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: CustomPaint(
            size: Size.infinite,
            painter: StickerPainter(
              sticker: sticker,
              ink: viewModel.inkOf(sticker),
              pictures: viewModel.pictures,
              onDark: _isForDarkPaper,
            ),
          ),
        ),
      ),
    ),
  );
}

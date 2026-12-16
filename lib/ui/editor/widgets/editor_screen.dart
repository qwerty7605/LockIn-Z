import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/notebook_page.dart';

import '../../core/layout/window_size.dart';
import '../view_models/editor_view_model.dart';
import 'page_canvas.dart';
import 'selection_bar.dart';
import 'tool_bar.dart';

/// Where the user writes: a page of the open notebook on a desk background.
/// Phones give the page nearly the whole screen and keep the tools at the
/// bottom; tablets leave a wider margin and show the tools at the top.
class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final StreamSubscription<void> _penFirstUsed;

  @override
  void initState() {
    super.initState();
    _penFirstUsed = context.read<EditorViewModel>().onPenFirstUsed.listen(
      (_) => _explainPenMode(),
    );
  }

  @override
  void dispose() {
    _penFirstUsed.cancel();
    super.dispose();
  }

  Future<void> _choosePaper(EditorViewModel viewModel) async {
    final current = viewModel.paper;
    final picked = await showDialog<PaperStyle>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Paper for this page'),
        children: [
          for (final style in PaperStyle.values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, style),
              child: Row(
                children: [
                  Icon(
                    style == current
                        ? Symbols.radio_button_checked
                        : Symbols.radio_button_unchecked,
                  ),
                  const SizedBox(width: 16),
                  Text(style.label),
                ],
              ),
            ),
        ],
      ),
    );
    if (picked != null) viewModel.setPaper(picked);
  }

  void _explainPenMode() {
    final viewModel = context.read<EditorViewModel>();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          'Pen detected. Fingers no longer draw, so your hand can rest on '
          'the screen.',
        ),
        action: SnackBarAction(
          label: 'Let fingers draw',
          onPressed: () => viewModel.setDrawWithFinger(true),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<EditorViewModel>();
    final notebook = viewModel.notebook;
    final isPhone = WindowSize.of(context) == WindowSize.compact;

    final Widget body;
    var canEdit = false;
    if (viewModel.isLoading) {
      // Loading from the local database takes a moment at most, so show
      // nothing rather than a spinner that would only flash.
      body = const SizedBox.shrink();
    } else if (viewModel.hasError) {
      body = const Center(child: Text("Couldn't open this notebook."));
    } else if (notebook == null || viewModel.pages.isEmpty) {
      body = const Center(child: Text('This notebook no longer exists.'));
    } else {
      canEdit = true;
      final page = viewModel.pages.first;
      body = SafeArea(
        top: false,
        child: Stack(
          children: [
            Positioned.fill(
              child: PageCanvas(
                ink: page,
                margin: isPhone ? 12 : 32,
                onPointerDown: (pointer) =>
                    viewModel.pointerDown(page, pointer),
                onPointerMove: viewModel.pointerMove,
                onPointerUp: viewModel.pointerUp,
                onPointerCancel: viewModel.pointerCancel,
              ),
            ),
            if (viewModel.hasSelection)
              Positioned(
                left: 12,
                right: 12,
                bottom: 16,
                child: Center(child: SelectionBar(viewModel: viewModel)),
              ),
          ],
        ),
      );
    }

    // Keyboard shortcuts for tablets with keyboards: Ctrl+Z, Ctrl+Y and
    // Ctrl+Shift+Z, or Cmd on Apple devices, and Delete or Backspace for
    // selected ink.
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.delete):
            viewModel.deleteSelection,
        const SingleActivator(LogicalKeyboardKey.backspace):
            viewModel.deleteSelection,
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true):
            viewModel.undo,
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true):
            viewModel.undo,
        const SingleActivator(LogicalKeyboardKey.keyY, control: true):
            viewModel.redo,
        const SingleActivator(
          LogicalKeyboardKey.keyZ,
          control: true,
          shift: true,
        ): viewModel.redo,
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true, shift: true):
            viewModel.redo,
      },
      child: Focus(
        autofocus: true,
        child: _scaffold(context, viewModel, body, canEdit, isPhone),
      ),
    );
  }

  Widget _scaffold(
    BuildContext context,
    EditorViewModel viewModel,
    Widget body,
    bool canEdit,
    bool isPhone,
  ) {
    final notebook = viewModel.notebook;
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      appBar: AppBar(
        title: Text(notebook?.title ?? ''),
        actions: [
          IconButton(
            tooltip: 'Undo',
            icon: const Icon(Icons.undo),
            onPressed: viewModel.canUndo ? viewModel.undo : null,
          ),
          IconButton(
            tooltip: 'Redo',
            icon: const Icon(Icons.redo),
            onPressed: viewModel.canRedo ? viewModel.redo : null,
          ),
          PopupMenuButton<_MenuItem>(
            tooltip: 'More options',
            onSelected: (item) => switch (item) {
              _MenuItem.drawWithFinger => viewModel.setDrawWithFinger(
                !viewModel.drawWithFinger,
              ),
              _MenuItem.paper => _choosePaper(viewModel),
            },
            itemBuilder: (context) => [
              CheckedPopupMenuItem(
                value: _MenuItem.drawWithFinger,
                checked: viewModel.drawWithFinger,
                child: const Text('Draw with finger'),
              ),
              PopupMenuItem(
                value: _MenuItem.paper,
                enabled: canEdit,
                child: const Text('Paper'),
              ),
            ],
          ),
        ],
        bottom: canEdit && !isPhone
            ? TabletToolBar(viewModel: viewModel)
            : null,
      ),
      body: body,
      bottomNavigationBar: canEdit && isPhone
          ? PhoneToolBar(viewModel: viewModel)
          : null,
    );
  }
}

enum _MenuItem { drawWithFinger, paper }

extension on PaperStyle {
  String get label => switch (this) {
    PaperStyle.blank => 'Blank',
    PaperStyle.lined => 'Lined',
    PaperStyle.grid => 'Grid',
    PaperStyle.dotted => 'Dotted',
  };
}

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/search_engine.dart';
import '../../core/menu_label.dart';
import '../../core/sheet.dart';
import '../../core/themes/app_theme.dart';
import '../view_models/browser_view_model.dart';
import '../web_page.dart';
import 'one_place.dart';

/// A picture downloaded from a web page: where it was saved, and its name.
typedef WebPicture = ({String path, String name});

/// Web search: a bar to search or type a web address in, and the website, or
/// how to use it before the first search. Its [BrowserViewModel] is provided
/// above it.
///
/// A picture held on the website is offered in a sheet, and [onPicture]
/// puts it on a page. With [onDrop], a held picture can also be dragged out
/// of the browser: [onDrop] gets it, still downloading, and where it was
/// dropped on the screen. Text selected on the website goes to [onText]
/// with a button, cut short if it's very long.
///
/// [onFloat] has it float in a small window, and [onClose] closes it. The
/// window has buttons of its own for both, so there they're null.
class BrowserView extends StatefulWidget {
  const BrowserView({
    super.key,
    required this.onPicture,
    required this.onText,
    this.onFloat,
    this.onClose,
    this.onDrop,
  });

  final Future<void> Function(WebPicture picture) onPicture;
  final void Function(String text, {required bool cut}) onText;
  final VoidCallback? onFloat;
  final VoidCallback? onClose;
  final void Function(Future<WebPicture> picture, Offset globalPosition)?
  onDrop;

  @override
  State<BrowserView> createState() => _BrowserViewState();
}

class _BrowserViewState extends State<BrowserView> {
  /// How long a finger stays on the page before it's asked whether a
  /// picture is held, and how often from then on. Android's hold takes
  /// 400 ms.
  static const _holdTime = Duration(milliseconds: 300);
  static const _holdCheck = Duration(milliseconds: 100);

  /// How long after the finger lifts the page may still say a picture was
  /// held, as reading one takes a moment.
  static const _lateHold = Duration(milliseconds: 800);

  /// How often the page is asked whether text is selected, and how many
  /// times after it was touched. While some is, it's asked on.
  static const _selectionCheck = Duration(milliseconds: 400);
  static const _selectionChecks = 8;

  /// How far a held picture must be dragged to be dropped rather than
  /// offered.
  static const _dragSlop = 24.0;

  late final BrowserViewModel _browser;
  final _address = TextEditingController();
  final _addressScroll = ScrollController();
  final _addressFocus = FocusNode();
  late final StreamSubscription<({LinkNotice notice, Uri url})> _notices;
  late final StreamSubscription<PageDialog> _dialogs;

  /// The most links explained without the user touching the page. Pages can
  /// follow links by themselves, over and over.
  static const _mostNotices = 3;
  var _noticesShown = 0;

  /// The finger or pen on the page, if any, and whether it's been there
  /// long enough to hold a picture.
  int? _pointer;
  Offset _pointerAt = Offset.zero;
  bool _holding = false;
  Timer? _holdTimer;
  Timer? _lateHoldTimer;
  Timer? _selectionTimer;
  var _selectionChecksLeft = 0;
  _PictureDrag? _drag;

  @override
  void initState() {
    super.initState();
    _browser = context.read<BrowserViewModel>()..addListener(_showAddress);
    _address.text = _browser.address;
    _addressFocus.addListener(_focusChanged);
    _notices = _browser.onLinkNotice.listen(_explainLink);
    _dialogs = _browser.onPageDialog.listen(_showDialog);
    // Ready for a search. Beside the pages, which have the keys, the box
    // can't take them by itself.
    if (!_browser.started) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _addressFocus.requestFocus();
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_browser.show());
      });
    }
  }

  @override
  void dispose() {
    _browser.removeListener(_showAddress);
    _notices.cancel();
    _dialogs.cancel();
    _holdTimer?.cancel();
    _lateHoldTimer?.cancel();
    _selectionTimer?.cancel();
    _drag?.remove();
    _address.dispose();
    _addressScroll.dispose();
    _addressFocus.dispose();
    super.dispose();
  }

  /// Shows the page's address, unless the user is typing another.
  void _showAddress() {
    if (_addressFocus.hasFocus || _address.text == _browser.address) return;
    _address.text = _browser.address;
    _showSite();
  }

  /// Scrolls the address back to its start, which says the website. Of a
  /// name too long to show, the end counts: `my-bank.com.log-in.site` is
  /// log-in.site's.
  void _showSite() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _addressFocus.hasFocus || !_addressScroll.hasClients) {
        return;
      }
      final position = _addressScroll.position;
      _addressScroll.jumpTo(
        (_siteWidth() - position.viewportDimension).clamp(
          0,
          position.maxScrollExtent,
        ),
      );
    });
  }

  /// How wide the website's name is in the address box.
  double _siteWidth() {
    final site = _browser.site;
    if (site == null) return 0;
    final painter = TextPainter(
      text: TextSpan(text: site, style: Theme.of(context).textTheme.bodyLarge),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  void _focusChanged() {
    if (_addressFocus.hasFocus) {
      // Typing replaces it.
      _address.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _address.text.length,
      );
    } else {
      _showAddress();
      _showSite();
    }
    setState(() {});
  }

  void _submit(String typed) {
    if (typed.trim().isEmpty) return;
    _addressFocus.unfocus();
    _noticesShown = 0;
    unawaited(_browser.submit(typed));
  }

  Future<void> _pickEngine() async {
    final picked = await showSearchEngineDialog(
      context,
      current: _browser.engine,
    );
    if (picked != null) await _browser.setEngine(picked);
  }

  Future<void> _copyLink(Uri url) async {
    await Clipboard.setData(ClipboardData(text: url.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Link copied.')));
  }

  /// Shows a page's own message, with whose it is, so it can't pass for the
  /// app's or the device's.
  Future<void> _showDialog(PageDialog dialog) async {
    if (!mounted) return dialog.answer(false);
    final agrees = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          dialog.site.isEmpty ? 'This page says' : '${dialog.site} says',
        ),
        content: SingleChildScrollView(child: Text(dialog.message)),
        actions: [
          if (dialog.again)
            TextButton(
              onPressed: () {
                _browser.silence();
                Navigator.pop(context, false);
              },
              child: const Text('Stop its messages'),
            ),
          if (dialog.asks)
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    dialog.answer(agrees ?? false);
  }

  void _explainLink(({LinkNotice notice, Uri url}) link) {
    if (!mounted || _noticesShown++ >= _mostNotices) return;
    final explained = switch (link.notice) {
      LinkNotice.otherApp =>
        "That link opens another app, which web search can't do.",
      LinkNotice.pdf =>
        "Web search can't open PDF files. Copy the link to open it in your "
            'browser app.',
      LinkNotice.download =>
        "That link downloads a file, which web search can't do. Copy the "
            'link to open it in your browser app.',
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(explained),
          persist: false,
          duration: const Duration(seconds: 6),
          action: link.notice == LinkNotice.otherApp
              ? null
              : SnackBarAction(
                  label: 'Copy link',
                  onPressed: () => _copyLink(link.url),
                ),
        ),
      );
  }

  void _pointerDown(PointerDownEvent event) {
    _noticesShown = 0;
    _watchSelection();
    // A second finger zooms.
    if (_pointer != null) return;
    _pointer = event.pointer;
    _pointerAt = event.position;
    _holding = false;
    _lateHoldTimer?.cancel();
    _holdTimer?.cancel();
    _holdTimer = Timer(_holdTime, () {
      _holding = true;
      _lookForPicture();
    });
  }

  /// Asks the page which picture is held, until it says or the hold is over.
  Future<void> _lookForPicture() async {
    while (mounted && _holding) {
      final held = await _browser.heldPicture();
      if (held != null) return _pictureHeld(held);
      await Future<void>.delayed(_holdCheck);
    }
  }

  /// Keeps an eye on whether text is selected, as touching the page may do.
  void _watchSelection() {
    _selectionChecksLeft = _selectionChecks;
    _selectionTimer ??= Timer.periodic(_selectionCheck, (timer) {
      if (_pointer == null && !_browser.hasSelectedText) _selectionChecksLeft--;
      if (_selectionChecksLeft < 0) {
        timer.cancel();
        _selectionTimer = null;
      } else {
        unawaited(_browser.checkSelection());
      }
    });
  }

  void _pointerMove(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    _pointerAt = event.position;
    _drag?.moveTo(event.position, overBrowser: _isOverBrowser(event.position));
  }

  void _pointerUp(PointerUpEvent event) => _pointerGone(event, lifted: true);

  void _pointerCancel(PointerCancelEvent event) =>
      _pointerGone(event, lifted: false);

  void _pointerGone(PointerEvent event, {required bool lifted}) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    _watchSelection();
    _holdTimer?.cancel();
    _lateHoldTimer = Timer(_lateHold, () => _holding = false);
    final drag = _drag;
    if (drag == null) return;
    _drag = null;
    drag.remove();
    if (!lifted) return;
    if ((event.position - drag.startAt).distance < _dragSlop) {
      _offer(drag.picture);
    } else if (!_isOverBrowser(event.position)) {
      widget.onDrop?.call(drag.picture, event.position);
    }
  }

  /// A picture on the page was held.
  void _pictureHeld(HeldPicture held) {
    if (!_holding || !mounted) return;
    // One picture for each hold.
    _holding = false;
    final picture = _browser.download(held)..ignore();
    final overlay = Overlay.maybeOf(context);
    if (widget.onDrop != null && _pointer != null && overlay != null) {
      _drag = _PictureDrag(
        picture: picture,
        startAt: _pointerAt,
        overlay: overlay,
      );
    } else {
      _offer(picture);
    }
  }

  /// Offers to put [picture] on a page.
  Future<void> _offer(Future<WebPicture> picture) async {
    final add = await showWebPictureSheet(context, picture);
    if (!add || !mounted) return;
    final WebPicture downloaded;
    try {
      downloaded = await picture;
    } catch (_) {
      // The sheet said so.
      return;
    }
    await widget.onPicture(downloaded);
  }

  Future<void> _addText() async {
    final messenger = ScaffoldMessenger.of(context);
    final taken = await _browser.takeSelectedText();
    if (!mounted) return;
    if (taken.text.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Select some text on the page first.')),
      );
      return;
    }
    widget.onText(taken.text, cut: taken.cut);
  }

  bool _isOverBrowser(Offset globalPosition) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return false;
    return (box.localToGlobal(Offset.zero) & box.size).contains(globalPosition);
  }

  @override
  Widget build(BuildContext context) {
    final browser = context.watch<BrowserViewModel>();
    final page = browser.page;
    final error = browser.error;
    return Column(
      children: [
        _bar(browser),
        SizedBox(
          height: 2,
          child: browser.isLoading
              ? LinearProgressIndicator(
                  // Moving until the page says how far it is.
                  value: browser.progress > 0 ? browser.progress : null,
                )
              : null,
        ),
        Expanded(
          child: page == null
              ? error == null
                    ? _StartHint(
                        engine: browser.engine,
                        canDrag: widget.onDrop != null,
                        onPickEngine: _pickEngine,
                      )
                    : _ErrorMessage(error: error, onRetry: browser.retry)
              : Stack(
                  children: [
                    // First, so it stays the same page as the rest changes.
                    Positioned.fill(
                      child: Listener(
                        onPointerDown: _pointerDown,
                        onPointerMove: _pointerMove,
                        onPointerUp: _pointerUp,
                        onPointerCancel: _pointerCancel,
                        child: OnePlace(what: page, child: page.view()),
                      ),
                    ),
                    if (error != null)
                      Positioned.fill(
                        child: _ErrorMessage(
                          error: error,
                          onRetry: browser.retry,
                        ),
                      ),
                    // Instead of the browser engine's own error.
                    if (browser.isBlank)
                      Positioned.fill(
                        child: ColoredBox(
                          color: Theme.of(context).colorScheme.surface,
                        ),
                      ),
                    if (browser.hasSelectedText && error == null)
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 24,
                        child: Center(
                          child: FloatingActionButton.extended(
                            heroTag: null,
                            onPressed: _addText,
                            icon: const Icon(LucideIcons.textQuote),
                            label: const Text('Add text to page'),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _bar(BrowserViewModel browser) {
    final url = browser.url;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            icon: const Icon(LucideIcons.arrowLeft),
            onPressed: browser.canGoBack ? browser.goBack : null,
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => TextField(
                controller: _address,
                scrollController: _addressScroll,
                focusNode: _addressFocus,
                autocorrect: false,
                textInputAction: TextInputAction.search,
                onSubmitted: _submit,
                decoration: InputDecoration(
                  hintText: 'Search or type a web address',
                  isDense: true,
                  // Where there's little room, the address needs it more.
                  prefixIcon: constraints.maxWidth < 240
                      ? null
                      : const Icon(LucideIcons.search, size: 20),
                  suffixIcon: _addressFocus.hasFocus && _address.text.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(LucideIcons.x, size: 20),
                          onPressed: _address.clear,
                        )
                      : null,
                ),
              ),
            ),
          ),
          PopupMenuButton<_MenuItem>(
            tooltip: 'More options',
            onSelected: (item) => switch (item) {
              _MenuItem.forward => browser.goForward(),
              _MenuItem.reload => browser.reload(),
              _MenuItem.engine => _pickEngine(),
              _MenuItem.copyLink => url == null ? null : _copyLink(url),
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _MenuItem.forward,
                enabled: browser.canGoForward,
                child: const MenuLabel(LucideIcons.arrowRight, 'Forward'),
              ),
              PopupMenuItem(
                value: _MenuItem.reload,
                enabled: browser.started,
                child: const MenuLabel(LucideIcons.rotateCw, 'Reload'),
              ),
              PopupMenuItem(
                value: _MenuItem.engine,
                child: MenuLabel(
                  LucideIcons.search,
                  'Search with ${browser.engine.label}',
                ),
              ),
              PopupMenuItem(
                value: _MenuItem.copyLink,
                enabled: url != null,
                child: const MenuLabel(LucideIcons.link, 'Copy link'),
              ),
            ],
          ),
          if (widget.onFloat case final onFloat?)
            IconButton(
              tooltip: 'Float over the page',
              icon: const Icon(LucideIcons.pictureInPicture2),
              onPressed: onFloat,
            ),
          if (widget.onClose case final onClose?)
            IconButton(
              tooltip: 'Close web search',
              icon: const Icon(LucideIcons.x),
              onPressed: onClose,
            ),
        ],
      ),
    );
  }
}

enum _MenuItem { forward, reload, engine, copyLink }

/// What web search is for and how to use it, before the first search.
class _StartHint extends StatelessWidget {
  const _StartHint({
    required this.engine,
    required this.canDrag,
    required this.onPickEngine,
  });

  final SearchEngine engine;
  final bool canDrag;
  final VoidCallback onPickEngine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final covers = CoverColors.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [covers.pairs[1].$1, covers.pairs[1].$2],
                  ),
                ),
                child: Icon(LucideIcons.globe, size: 44, color: covers.ink),
              ),
              const SizedBox(height: 20),
              Text(
                'Search the web',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Look things up without leaving your notes.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              _Tip(
                icon: LucideIcons.imagePlus,
                text: canDrag
                    ? 'Hold a picture to add it to your page, or drag it '
                          'onto the page.'
                    : 'Hold a picture to add it to your page.',
              ),
              const SizedBox(height: 12),
              const _Tip(
                icon: LucideIcons.textSelect,
                text: 'Select text, then tap "Add text to page".',
              ),
              const SizedBox(height: 20),
              TextButton.icon(
                onPressed: onPickEngine,
                icon: const Icon(LucideIcons.search, size: 18),
                label: Text('Searching with ${engine.label}'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: theme.colorScheme.secondaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: 18,
            color: theme.colorScheme.onSecondaryContainer,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(text, style: theme.textTheme.bodyMedium),
          ),
        ),
      ],
    );
  }
}

/// Why the page couldn't be shown, over the browser engine's own message.
class _ErrorMessage extends StatelessWidget {
  const _ErrorMessage({required this.error, required this.onRetry});

  final WebPageError error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, title, explained) = switch (error.problem) {
      WebPageProblem.offline => (
        LucideIcons.wifiOff,
        "You're offline",
        'Connect to the internet, then try again.',
      ),
      WebPageProblem.noSuchSite => (
        LucideIcons.globe,
        "Can't find this website",
        'Check the web address, or search for it instead.',
      ),
      WebPageProblem.notSecure => (
        LucideIcons.lockOpen,
        "This website isn't secure",
        'It has no https, so others on the same Wi-Fi could read or change '
            'what it shows. Look for another website.',
      ),
      WebPageProblem.notProven => (
        LucideIcons.shieldAlert,
        'This may not be the real website',
        "It can't prove that it is, so web search won't open it. Somebody "
            'on the same Wi-Fi may be pretending to be it.',
      ),
      WebPageProblem.ended => (
        LucideIcons.triangleAlert,
        'This page stopped working',
        "It may have needed more memory than there is. Your notes aren't "
            'affected.',
      ),
      WebPageProblem.other => (
        LucideIcons.triangleAlert,
        "Can't open this page",
        'The website may be down. Try again in a moment.',
      ),
    };
    return ColoredBox(
      color: theme.colorScheme.surface,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                explained,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(LucideIcons.rotateCw, size: 18),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A held picture following the finger, until it's dropped.
class _PictureDrag {
  _PictureDrag({
    required this.picture,
    required this.startAt,
    required OverlayState overlay,
  }) : _at = ValueNotifier(startAt) {
    _entry = OverlayEntry(
      builder: (context) => ValueListenableBuilder(
        valueListenable: _at,
        builder: (context, at, _) {
          final box = overlay.context.findRenderObject() as RenderBox?;
          final local = box == null ? at : box.globalToLocal(at);
          return Positioned(
            // Above the finger, so the finger doesn't hide it.
            left: local.dx - _size / 2,
            top: local.dy - _size - 24,
            child: IgnorePointer(
              child: _DraggedPicture(
                picture: picture,
                overPage: !_overBrowser.value,
              ),
            ),
          );
        },
      ),
    );
    overlay.insert(_entry);
  }

  static const _size = 96.0;

  final Future<WebPicture> picture;
  final Offset startAt;
  final ValueNotifier<Offset> _at;
  final _overBrowser = ValueNotifier(true);
  late final OverlayEntry _entry;

  void moveTo(Offset at, {required bool overBrowser}) {
    _overBrowser.value = overBrowser;
    _at.value = at;
  }

  void remove() {
    _entry
      ..remove()
      ..dispose();
    _at.dispose();
    _overBrowser.dispose();
  }
}

class _DraggedPicture extends StatelessWidget {
  const _DraggedPicture({required this.picture, required this.overPage});

  final Future<WebPicture> picture;
  final bool overPage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          elevation: 8,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          color: theme.colorScheme.surfaceContainerHigh,
          child: SizedBox.square(
            dimension: _PictureDrag._size,
            child: FutureBuilder(
              future: picture,
              builder: (context, snapshot) => switch (snapshot) {
                AsyncSnapshot(hasData: true, :final data?) => Image.file(
                  File(data.path),
                  fit: BoxFit.cover,
                  cacheWidth: 400,
                  errorBuilder: (_, _, _) =>
                      const Icon(LucideIcons.image, size: 36),
                ),
                AsyncSnapshot(hasError: true) => const Icon(
                  LucideIcons.triangleAlert,
                  size: 36,
                ),
                _ => const Center(
                  child: SizedBox.square(
                    dimension: 28,
                    child: CircularProgressIndicator(strokeWidth: 3),
                  ),
                ),
              },
            ),
          ),
        ),
        const SizedBox(height: 6),
        DecoratedBox(
          decoration: ShapeDecoration(
            color: theme.colorScheme.inverseSurface,
            shape: const StadiumBorder(),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Text(
              overPage ? 'Drop on a page' : 'Drag onto your page',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onInverseSurface,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Shows [picture] as it downloads, and asks whether to put it on the page.
/// True if the user wants it there.
Future<bool> showWebPictureSheet(
  BuildContext context,
  Future<WebPicture> picture,
) async =>
    await showSheet<bool>(
      context,
      builder: (context) => _PictureSheet(picture: picture),
    ) ??
    false;

class _PictureSheet extends StatelessWidget {
  const _PictureSheet({required this.picture});

  final Future<WebPicture> picture;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: FutureBuilder(
          future: picture,
          builder: (context, snapshot) {
            final downloaded = snapshot.data;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Add this picture to your page?',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 200,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: ColoredBox(
                      color: theme.colorScheme.surfaceContainerHighest,
                      child: switch (snapshot) {
                        AsyncSnapshot(hasError: true) => const _SheetNote(
                          icon: LucideIcons.triangleAlert,
                          text:
                              "Couldn't download this picture. The website "
                              'may not allow it, or you may be offline.',
                        ),
                        _ when downloaded != null => Image.file(
                          File(downloaded.path),
                          fit: BoxFit.contain,
                          cacheHeight: 800,
                          errorBuilder: (_, _, _) => const _SheetNote(
                            icon: LucideIcons.image,
                            text: "Can't show this picture here.",
                          ),
                        ),
                        _ => const Center(child: CircularProgressIndicator()),
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: downloaded == null
                          ? null
                          : () => Navigator.pop(context, true),
                      icon: const Icon(LucideIcons.imagePlus, size: 18),
                      label: const Text('Add to page'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SheetNote extends StatelessWidget {
  const _SheetNote({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 32, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 8),
            Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks which website to search with, [current] being the one used now.
/// Null if the user leaves it.
Future<SearchEngine?> showSearchEngineDialog(
  BuildContext context, {
  required SearchEngine current,
}) => showDialog<SearchEngine>(
  context: context,
  builder: (context) => SimpleDialog(
    title: const Text('Search with'),
    children: [
      for (final engine in SearchEngine.values)
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          selected: engine == current,
          title: Text(engine.label),
          trailing: engine == current ? const Icon(LucideIcons.check) : null,
          onTap: () => Navigator.pop(context, engine),
        ),
    ],
  ),
);

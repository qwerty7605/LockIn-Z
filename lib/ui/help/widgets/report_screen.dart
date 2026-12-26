import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../data/services/picture_files.dart';
import '../../../domain/models/problem_report.dart';
import '../../core/keyboard.dart';
import '../../core/layout/window_size.dart';
import '../../core/screen_title.dart';
import '../../core/try_or_tell.dart';
import '../view_models/report_view_model.dart';

/// Writes a report of a problem and sends it with an app the user picks. It
/// shows everything that's sent, and sends nothing by itself.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  late final _words = TextEditingController(
    text: context.read<ReportViewModel>().words,
  );
  ScreenFacts? _screen;
  bool _showsAll = false;
  bool _isSending = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    final screen = (
      width: size.width,
      height: size.height,
      wordSize: MediaQuery.textScalerOf(context).scale(14) / 14,
      isDark: Theme.of(context).brightness == Brightness.dark,
    );
    if (screen == _screen) return;
    _screen = screen;
    context.read<ReportViewModel>().gather(screen);
  }

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  Future<void> _addPictures() async {
    closeKeyboard();
    final messenger = ScaffoldMessenger.of(context);
    final failed = await tryOrTell(
      context,
      context.read<ReportViewModel>().addPictures,
      "Couldn't get the pictures.",
    );
    if (failed == null || failed == 0) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          failed == 1
              ? "A picture couldn't be read."
              : "$failed pictures couldn't be read.",
        ),
      ),
    );
  }

  Future<void> _send(BuildContext button) async {
    closeKeyboard();
    final viewModel = context.read<ReportViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final box = button.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    setState(() => _isSending = true);
    final result = await tryOrTell(context, () async {
      await viewModel.ready;
      final text = viewModel.text;
      final pictures = viewModel.pictures;
      // Some apps, such as Messenger, take only the pictures.
      if (pictures.isNotEmpty) {
        await Clipboard.setData(ClipboardData(text: text));
      }
      final names = [
        for (final (i, picture) in pictures.indexed)
          'Problem ${i + 1}.${picture.format.extension}',
      ];
      return SharePlus.instance.share(
        ShareParams(
          text: text,
          subject: 'LockIn Z: a problem',
          files: pictures.isEmpty
              ? null
              : [
                  for (final (i, picture) in pictures.indexed)
                    XFile.fromData(
                      picture.bytes,
                      mimeType: picture.format.mimeType,
                      name: names[i],
                    ),
                ],
          fileNameOverrides: pictures.isEmpty ? null : names,
          sharePositionOrigin: origin,
        ),
      );
    }, "Couldn't share the report.");
    if (!mounted) return;
    setState(() => _isSending = false);
    if (result == null || result.status == ShareResultStatus.dismissed) return;
    // The phone only tells that they picked an app, not what they did there.
    final isSent = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Did you send it?'),
        content: const Text('If not, your report is still here.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not yet'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes'),
          ),
        ],
      ),
    );
    if (isSent != true || !mounted) return;
    viewModel.sent();
    navigator.pop();
    messenger.showSnackBar(
      const SnackBar(content: Text('Thanks for telling.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ReportViewModel>();
    final theme = Theme.of(context);
    final device = deviceName(context);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Scaffold(
      appBar: AppBar(title: const ScreenTitle('Report a problem')),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.only(
                top: 8,
                bottom: 24 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: _words,
                    onChanged: viewModel.setWords,
                    minLines: 4,
                    maxLines: 12,
                    maxLength: longestReport,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: "What's wrong, or missing?",
                      hintText: 'What did you do, and what happened then?',
                      alignLabelWithHint: true,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final (i, picture) in viewModel.pictures.indexed)
                        _Picture(
                          picture: picture,
                          number: i + 1,
                          onRemove: () => viewModel.removePicture(picture),
                        ),
                      if (viewModel.hasRoomForPictures)
                        OutlinedButton.icon(
                          onPressed: viewModel.isPicking ? null : _addPictures,
                          icon: const Icon(LucideIcons.imagePlus),
                          label: const Text('Add a picture'),
                        ),
                    ],
                  ),
                ),
                SwitchListTile(
                  title: Text('Tell about the app and this $device too'),
                  subtitle: Text(
                    "The app's version, what $device this is, its free space, "
                    'and errors the app noted. Nothing from your notes.',
                  ),
                  value: viewModel.sendsFacts,
                  onChanged: viewModel.setSendsFacts,
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: TextButton.icon(
                      onPressed: () => setState(() => _showsAll = !_showsAll),
                      icon: Icon(
                        _showsAll
                            ? LucideIcons.chevronUp
                            : LucideIcons.chevronDown,
                      ),
                      label: const Text("See what's sent"),
                    ),
                  ),
                ),
                if (_showsAll)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: SelectableText(
                      viewModel.text,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Builder(
                    builder: (button) => FilledButton.icon(
                      onPressed: viewModel.canSend && !_isSending
                          ? () => _send(button)
                          : null,
                      icon: const Icon(LucideIcons.send),
                      label: const Text('Send'),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    [
                      'You pick the app to send it with, such as Messenger or '
                          'Gmail, and who gets it. LockIn Z sends nothing by '
                          'itself.',
                      if (viewModel.pictures.isNotEmpty)
                        'Some apps take only the pictures. The words are copied '
                            'too, so you can paste them there.',
                    ].join(' '),
                    style: quiet,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A picture that goes along, small, with a button to leave it out.
class _Picture extends StatelessWidget {
  const _Picture({
    required this.picture,
    required this.number,
    required this.onRemove,
  });

  final KeptPicture picture;
  final int number;
  final VoidCallback onRemove;

  static const _size = 104.0;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: _size,
    child: Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            picture.bytes,
            semanticLabel: 'Picture $number',
            fit: BoxFit.cover,
            cacheWidth: (_size * MediaQuery.devicePixelRatioOf(context) * 2)
                .round(),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.topEnd,
          child: IconButton.filledTonal(
            onPressed: onRemove,
            tooltip: 'Leave out picture $number',
            visualDensity: VisualDensity.compact,
            iconSize: 16,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 32, height: 32),
            icon: const Icon(LucideIcons.x),
          ),
        ),
      ],
    ),
  );
}

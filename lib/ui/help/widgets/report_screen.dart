import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../data/repositories/problem_repository.dart';
import '../../../data/services/picture_files.dart';
import '../../../domain/models/problem_report.dart';
import '../../core/keyboard.dart';
import '../../core/layout/window_size.dart';
import '../../core/screen_title.dart';
import '../../core/try_or_tell.dart';
import '../view_models/report_view_model.dart';

/// Writes feedback on any part of the app, and opens the email app with it or another
/// app the user picks. It shows everything that's sent, and sends nothing by
/// itself.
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

  Future<void> _email() {
    final messenger = ScaffoldMessenger.of(context);
    final device = deviceName(context);
    return _send("Couldn't open the email app.", (viewModel) async {
      if (await viewModel.writeEmail()) return true;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'This $device has no email app. Send it another way instead.',
          ),
        ),
      );
      return false;
    });
  }

  Future<void> _share(BuildContext button) {
    final box = button.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    return _send("Couldn't share your feedback.", (viewModel) async {
      await viewModel.ready;
      final text = viewModel.text;
      final pictures = viewModel.pictures;
      // Some apps, such as Messenger, take only the pictures.
      if (pictures.isNotEmpty) {
        await Clipboard.setData(ClipboardData(text: text));
      }
      final names = [
        for (final (i, picture) in pictures.indexed)
          ProblemRepository.pictureName(picture, i),
      ];
      final result = await SharePlus.instance.share(
        ShareParams(
          text: text,
          subject: viewModel.kind.subject,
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
      return result.status != ShareResultStatus.dismissed;
    });
  }

  /// Hands the report to another app with [open], which says whether one
  /// opened, and says [failure] if that fails.
  Future<void> _send(
    String failure,
    Future<bool> Function(ReportViewModel viewModel) open,
  ) async {
    closeKeyboard();
    final viewModel = context.read<ReportViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _isSending = true);
    final opened = await tryOrTell(context, () => open(viewModel), failure);
    if (!mounted) return;
    setState(() => _isSending = false);
    if (opened != true) return;
    // The phone only tells that another app opened, not what they did there.
    final isSent = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Did you send it?'),
        content: const Text('If not, your words are still here.'),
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
    final canSend = viewModel.canSend && !_isSending;
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Scaffold(
      appBar: AppBar(title: const ScreenTitle('Send feedback')),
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
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final kind in FeedbackKind.values)
                        ChoiceChip(
                          label: Text(kind.label),
                          selected: kind == viewModel.kind,
                          onSelected: (_) => viewModel.setKind(kind),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: _words,
                    onChanged: viewModel.setWords,
                    minLines: 4,
                    maxLines: 12,
                    maxLength: longestReport,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: switch (viewModel.kind) {
                        FeedbackKind.problem => "What's wrong?",
                        FeedbackKind.idea => "What's your idea?",
                        FeedbackKind.other => 'What would you like to say?',
                      },
                      hintText: switch (viewModel.kind) {
                        FeedbackKind.problem =>
                          'What did you do, and what happened then?',
                        FeedbackKind.idea => 'What would it help you with?',
                        FeedbackKind.other => null,
                      },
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
                if (viewModel.reportsTo case final address?) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: FilledButton.icon(
                      onPressed: canSend ? _email : null,
                      icon: const Icon(LucideIcons.mail),
                      label: const Text('Send by email'),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Your email app opens with this written in it, to '
                      '$address. You send it there: LockIn Z sends nothing by '
                      'itself. As with any email, your email address shows.',
                      style: quiet,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Builder(
                      builder: (button) => OutlinedButton.icon(
                        onPressed: canSend ? () => _share(button) : null,
                        icon: const Icon(LucideIcons.share2),
                        label: const Text('Send another way'),
                      ),
                    ),
                  ),
                ] else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Builder(
                      builder: (button) => FilledButton.icon(
                        onPressed: canSend ? () => _share(button) : null,
                        icon: const Icon(LucideIcons.send),
                        label: const Text('Send'),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    [
                      'You pick the app, such as Messenger, and who gets it.',
                      if (viewModel.reportsTo == null)
                        'LockIn Z sends nothing by itself.',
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

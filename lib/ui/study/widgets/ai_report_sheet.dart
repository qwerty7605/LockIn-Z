import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/problem_repository.dart';
import '../../../data/services/ai_reports.dart';
import '../../../domain/models/ai_report.dart';
import '../../../domain/models/problem_report.dart';
import '../../../routing/routes.dart';
import '../../core/layout/window_size.dart';
import '../../core/sheet.dart';

const _sides = EdgeInsets.symmetric(horizontal: sheetMargin);

/// Reports a [work] of the AI, which wrote [text].
class ReportAiButton extends StatelessWidget {
  const ReportAiButton({super.key, required this.work, required this.text});

  final AiWork work;
  final String text;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => showAiReportSheet(context, work: work, text: text),
    icon: const Icon(LucideIcons.flag),
    label: Text(work.report),
  );
}

/// Lets the user say what's wrong with what the AI wrote, and send it.
Future<void> showAiReportSheet(
  BuildContext context, {
  required AiWork work,
  required String text,
}) => showSheet<void>(
  context,
  builder: (_) => _AiReportSheet(
    work: work,
    text: text,
    reports: context.read<AiReports>(),
    problems: context.read<ProblemRepository?>(),
    messenger: ScaffoldMessenger.of(context),
    router: GoRouter.maybeOf(context),
  ),
);

class _AiReportSheet extends StatefulWidget {
  const _AiReportSheet({
    required this.work,
    required this.text,
    required this.reports,
    required this.problems,
    required this.messenger,
    required this.router,
  });

  final AiWork work;
  final String text;
  final AiReports reports;
  final ProblemRepository? problems;
  final ScaffoldMessengerState messenger;
  final GoRouter? router;

  @override
  State<_AiReportSheet> createState() => _AiReportSheetState();
}

class _AiReportSheetState extends State<_AiReportSheet> {
  final _words = TextEditingController();
  AiFault? _fault;
  bool _showsAll = false;
  bool _isSending = false;

  /// What went wrong with sending it; null if nothing did.
  AiReportResult? _failed;

  AiReport get _report => AiReport(
    work: widget.work,
    fault: _fault!,
    text: widget.text,
    words: _words.text,
  );

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _isSending = true;
      _failed = null;
    });
    final result = await widget.reports.send(_report);
    if (!mounted) return;
    if (result != AiReportResult.sent) {
      setState(() {
        _isSending = false;
        _failed = result;
      });
      return;
    }
    Navigator.pop(context);
    widget.messenger.showSnackBar(
      const SnackBar(content: Text('Thanks for telling.')),
    );
  }

  /// Goes on in Send feedback, which any app can send. What was being
  /// written there stays, below it.
  void _sendAnotherWay() {
    final problems = widget.problems!;
    final (kind: _, :words, :pictures) = problems.draft;
    problems.draft = (
      kind: FeedbackKind.problem,
      words: words.isEmpty ? '$_report' : '$_report\n\n$words',
      pictures: pictures,
    );
    Navigator.pop(context);
    widget.router!.push(Routes.reportPath);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      shrinkWrap: true,
      padding: EdgeInsets.only(bottom: 24 + coveredBottom(context)),
      children: [
        SheetTitle("What's wrong with this ${widget.work.name}?"),
        RadioGroup<AiFault>(
          groupValue: _fault,
          onChanged: (fault) => setState(() => _fault = fault),
          child: Column(
            children: [
              for (final fault in AiFault.values)
                RadioListTile(
                  contentPadding: sheetRowFromChoice,
                  value: fault,
                  title: Text(fault.text),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: _sides,
          child: TextField(
            controller: _words,
            minLines: 1,
            maxLines: 4,
            maxLength: AiReport.mostWords,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Anything to add? You can leave this empty.',
            ),
          ),
        ),
        Padding(
          padding: _sides,
          child: Text(
            'This goes to whoever makes LockIn Z, with what the AI wrote, '
            'which can say things from your notes. Your name and the notes '
            "themselves don't go along.",
            style: theme.textTheme.bodyMedium,
          ),
        ),
        _WordButton(
          icon: _showsAll ? LucideIcons.chevronUp : LucideIcons.chevronDown,
          words: 'See what the AI wrote',
          onPressed: () => setState(() => _showsAll = !_showsAll),
        ),
        if (_showsAll)
          Container(
            margin: _sides,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              AiReport(
                work: widget.work,
                fault: AiFault.other,
                text: widget.text,
              ).text,
            ),
          ),
        if (_failed case final failed?) ...[
          const SizedBox(height: 8),
          Padding(
            padding: _sides,
            child: Text(
              failed == AiReportResult.offline
                  ? "Couldn't send it. Check your internet and try again."
                  : "It can't be sent from here right now.",
            ),
          ),
          if (widget.problems != null && widget.router != null)
            _WordButton(words: 'Send another way', onPressed: _sendAnotherWay),
        ],
        const SizedBox(height: 16),
        Padding(
          padding: _sides,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _fault == null || _isSending ? null : _send,
                child: Text(_isSending ? 'Sending…' : 'Send'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A button that's only [words], which start where the other ones do.
class _WordButton extends StatelessWidget {
  const _WordButton({this.icon, required this.words, required this.onPressed});

  final IconData? icon;
  final String words;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    // It has 12 of its own beside them.
    padding: const EdgeInsets.symmetric(horizontal: sheetMargin - 12),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        icon: icon == null ? null : Icon(icon),
        label: Text(words),
        onPressed: onPressed,
      ),
    ),
  );
}

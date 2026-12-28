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
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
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
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + coveredBottom(context) + MediaQuery.viewInsetsOf(context).bottom,
      ),
      children: [
        Text(
          "What's wrong with this ${widget.work.name}?",
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        RadioGroup<AiFault>(
          groupValue: _fault,
          onChanged: (fault) => setState(() => _fault = fault),
          child: Column(
            children: [
              for (final fault in AiFault.values)
                RadioListTile(
                  contentPadding: EdgeInsets.zero,
                  value: fault,
                  title: Text(fault.text),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _words,
          minLines: 1,
          maxLines: 4,
          maxLength: AiReport.mostWords,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Anything to add? You can leave this empty.',
          ),
        ),
        Text(
          'This goes to whoever makes LockIn Z, with what the AI wrote, which '
          'can say things from your notes. Your name and the notes themselves '
          "don't go along.",
          style: theme.textTheme.bodyMedium,
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => setState(() => _showsAll = !_showsAll),
            icon: Icon(
              _showsAll ? LucideIcons.chevronUp : LucideIcons.chevronDown,
            ),
            label: const Text('See what the AI wrote'),
          ),
        ),
        if (_showsAll)
          Container(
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
          Text(
            failed == AiReportResult.offline
                ? "Couldn't send it. Check your internet and try again."
                : "It can't be sent from here right now.",
          ),
          if (widget.problems != null && widget.router != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: _sendAnotherWay,
                child: const Text('Send another way'),
              ),
            ),
        ],
        const SizedBox(height: 16),
        Row(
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
      ],
    );
  }
}

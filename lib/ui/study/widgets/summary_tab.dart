import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/services/phone_voice.dart';
import '../../../domain/models/ai_report.dart';
import '../../../domain/models/summary.dart';
import '../../reading/view_models/reading_view_model.dart';
import '../../reading/widgets/reading_bar.dart';
import '../view_models/study_view_model.dart';
import 'ai_report_sheet.dart';
import 'plan_note.dart';
import 'study_messages.dart';
import 'focus_sheet.dart';

/// The AI's summary of the notebook's notes.
class SummaryTab extends StatelessWidget {
  const SummaryTab({super.key, required this.viewModel});

  final StudyViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final summary = viewModel.summary;
    void make() => askThenMake(context, viewModel, StudyMaking.summary);
    if (viewModel.isMakingSummary) {
      return Making(
        'Reading your notes and writing a summary…',
        scanProgress: viewModel.scanProgress,
      );
    }
    if (summary == null) {
      return ListView(
        children: [
          if (!viewModel.canUseAi) const AiOffCard(),
          StartCard(
            icon: LucideIcons.fileText,
            text:
                "The AI reads this notebook's notes and sums up the main "
                'ideas, to revise from.',
            action: 'Make summary',
            onPressed: viewModel.canMake ? make : null,
          ),
          PlanNote(viewModel: viewModel),
        ],
      );
    }
    return _SummaryText(
      // A new one starts from its top, and isn't read by itself.
      key: ValueKey(summary.createdAt),
      viewModel: viewModel,
      summary: summary,
      onMake: viewModel.canMake ? make : null,
    );
  }
}

class _SummaryText extends StatefulWidget {
  const _SummaryText({
    super.key,
    required this.viewModel,
    required this.summary,
    required this.onMake,
  });

  final StudyViewModel viewModel;
  final NotebookSummary summary;

  /// Null while it can't be made again.
  final VoidCallback? onMake;

  @override
  State<_SummaryText> createState() => _SummaryTextState();
}

class _SummaryTextState extends State<_SummaryText> {
  /// The headings and points in order, as they're read aloud.
  late final _parts = [
    for (final section in widget.summary.sections) ...[
      if (section.heading.isNotEmpty) section.heading,
      ...section.points,
    ],
  ];
  late final _keys = [for (final _ in _parts) GlobalKey()];
  ReadingViewModel? _reading;

  void _read() {
    final messenger = ScaffoldMessenger.of(context);
    final reading = ReadingViewModel(
      voice: context.read(),
      settings: context.read(),
      source: ReadyTexts(_parts),
      onPart: _show,
      onEnd: (why) {
        if (!mounted) return;
        _stop();
        if (readingEndText(why) case final text?) {
          messenger.showSnackBar(SnackBar(content: Text(text)));
        }
      },
    );
    setState(() => _reading = reading);
  }

  void _stop() {
    final reading = _reading;
    setState(() => _reading = null);
    reading?.dispose();
  }

  /// Scrolls to the part being read, and marks it.
  void _show(int part) {
    setState(() {});
    final at = _keys[part].currentContext;
    if (at == null) return;
    Scrollable.ensureVisible(
      at,
      alignment: 0.3,
      duration: const Duration(milliseconds: 300),
    );
  }

  @override
  void dispose() {
    _reading?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reading = _reading;
    var next = 0;
    Widget part(Widget child) {
      final index = next++;
      return Container(
        key: _keys[index],
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: reading != null && !reading.isLoading && reading.part == index
              ? theme.colorScheme.surfaceContainerHighest
              : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: child,
      );
    }

    final text = SelectionArea(
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          8,
          8,
          8,
          reading != null ? 16 : 32 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          if (reading == null &&
              (context.read<PhoneVoice?>()?.isAvailable ?? false))
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: _read,
                icon: const Icon(LucideIcons.volume2),
                label: const Text('Read aloud'),
              ),
            ),
          for (final section in widget.summary.sections) ...[
            if (section.heading.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 4),
                child: part(
                  Text(
                    section.heading,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            for (final point in section.points)
              part(
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('•  '),
                    Expanded(child: Text(point)),
                  ],
                ),
              ),
            const SizedBox(height: 8),
          ],
          const Divider(height: 32, indent: 8, endIndent: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Made '
                    '${MaterialLocalizations.of(context).formatMediumDate(widget.summary.createdAt.toLocal())}'
                    ' from your notes.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: widget.onMake,
                  icon: const Icon(LucideIcons.refreshCw),
                  label: const Text('Make again'),
                ),
              ],
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ReportAiButton(
              work: AiWork.summary,
              text: [
                for (final section in widget.summary.sections)
                  [
                    if (section.heading.isNotEmpty) section.heading,
                    for (final point in section.points) '- $point',
                  ].join('\n'),
              ].join('\n\n'),
            ),
          ),
          if (!widget.viewModel.canUseAi) const AiOffCard(),
          PlanNote(viewModel: widget.viewModel),
        ],
      ),
    );
    return Column(
      children: [
        Expanded(child: text),
        if (reading != null)
          Padding(
            padding: EdgeInsets.fromLTRB(
              12,
              8,
              12,
              12 + MediaQuery.paddingOf(context).bottom,
            ),
            child: ReadingBar(reading: reading, onClose: _stop),
          ),
      ],
    );
  }
}

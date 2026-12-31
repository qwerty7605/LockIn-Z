import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../routing/routes.dart';
import '../../core/title_name.dart';
import '../view_models/study_view_model.dart';
import 'flashcards_tab.dart';
import 'quiz_tab.dart';
import 'summary_tab.dart';

/// What a notebook has to study with, in the order it's shown.
enum StudyTab { summary, flashcards, quiz }

/// What the AI makes from a notebook's notes, to study with.
class StudyScreen extends StatelessWidget {
  const StudyScreen({super.key, this.firstTab = StudyTab.summary});

  /// What it opens with.
  final StudyTab firstTab;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<StudyViewModel>();
    final tabs = [
      (label: 'Summary', view: SummaryTab(viewModel: viewModel)),
      (label: 'Flashcards', view: FlashcardsTab(viewModel: viewModel)),
      (label: 'Quiz', view: QuizTab(viewModel: viewModel)),
    ];
    return DefaultTabController(
      length: tabs.length,
      initialIndex: firstTab.index,
      child: Scaffold(
        appBar: AppBar(
          title: TitleName(
            viewModel.notebookTitle.isEmpty
                ? 'Study guide'
                : 'Study guide: ${viewModel.notebookTitle}',
          ),
          actions: [
            IconButton(
              tooltip: 'Send feedback',
              icon: const Icon(LucideIcons.messageSquareText),
              onPressed: () => context.push(Routes.reportPath),
            ),
          ],
          bottom: TabBar(
            // Leaves "Flashcards" its room on a phone with big words.
            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
            tabs: [for (final tab in tabs) Tab(text: tab.label)],
          ),
        ),
        body: viewModel.isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  for (final tab in tabs)
                    SafeArea(
                      top: false,
                      bottom: false,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 700),
                          child: tab.view,
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

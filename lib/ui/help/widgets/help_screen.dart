import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../domain/models/help_topic.dart';
import '../../../domain/models/help_topics.dart';
import '../../../routing/routes.dart';
import '../../core/keyboard.dart';
import '../../core/layout/window_size.dart';
import '../../core/screen_title.dart';
import '../../core/sheet.dart';
import '../../core/try_or_tell.dart';
import '../../menu/app_part.dart';
import '../../notebooks/practice_notebook.dart';
import '../view_models/help_view_model.dart';

/// How to do things in the app, by subject or by what the user looks for,
/// and where to go with a problem. It works without internet.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<HelpViewModel>();
    return Scaffold(
      appBar: AppBar(title: const ScreenTitle('Help and feedback')),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding:
            const EdgeInsets.only(top: 8, bottom: 24) + rowMargins(context),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: _SearchBox(onChanged: viewModel.search),
          ),
          if (!viewModel.isSearching) ...[
            ListTile(
              leading: const Icon(LucideIcons.lightbulb),
              title: const Text('Show me around'),
              subtitle: const Text(
                'What the buttons on the home screen and in a notebook '
                'are for',
              ),
              onTap: () => _showAround(context),
            ),
            for (final group in helpGroups) _Group(group),
          ] else if (viewModel.found.isEmpty)
            const ListTile(
              title: Text('Nothing found'),
              subtitle: Text('Try another word, such as "alarm".'),
            )
          else
            for (final topic in viewModel.found) _Topic(topic),
          const Divider(indent: 16, endIndent: 16, height: 24),
          ListTile(
            leading: const Icon(LucideIcons.messageSquareText),
            title: const Text('Send feedback'),
            subtitle: const Text(
              "Something doesn't work, you miss something, or an idea",
            ),
            onTap: () => context.push(Routes.reportPath),
          ),
          const Divider(indent: 16, endIndent: 16, height: 24),
          _About(version: viewModel.appVersion),
        ],
      ),
    );
  }
}

class _SearchBox extends StatefulWidget {
  const _SearchBox({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  State<_SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<_SearchBox> {
  final _words = TextEditingController();

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  void _clear() {
    _words.clear();
    widget.onChanged('');
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _words,
    textInputAction: TextInputAction.search,
    onChanged: widget.onChanged,
    decoration: InputDecoration(
      hintText: 'Search help',
      prefixIcon: const Icon(LucideIcons.search),
      suffixIcon: ListenableBuilder(
        listenable: _words,
        builder: (context, _) => _words.text.isEmpty
            ? const SizedBox.shrink()
            : IconButton(
                icon: const Icon(LucideIcons.x),
                tooltip: 'Clear',
                onPressed: _clear,
              ),
      ),
    ),
  );
}

class _Group extends StatelessWidget {
  const _Group(this.group);

  final HelpGroup group;

  @override
  Widget build(BuildContext context) => ExpansionTile(
    key: PageStorageKey(group.kind),
    leading: Icon(switch (group.kind) {
      HelpKind.notebooks => LucideIcons.notebook,
      HelpKind.writing => LucideIcons.penLine,
      HelpKind.pages => LucideIcons.images,
      HelpKind.studying => LucideIcons.graduationCap,
      HelpKind.planning => LucideIcons.calendarDays,
      HelpKind.keeping => LucideIcons.shieldCheck,
      HelpKind.trouble => LucideIcons.wrench,
    }),
    title: Text(group.title),
    subtitle: Text(
      group.about,
      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
    // Its lines above and below cross the whole screen.
    shape: const Border(),
    collapsedShape: const Border(),
    // Words stay plain when it's open.
    textColor: Theme.of(context).colorScheme.onSurface,
    childrenPadding: const EdgeInsets.only(left: 40, bottom: 8),
    children: [for (final topic in group.topics) _Topic(topic)],
  );
}

class _Topic extends StatelessWidget {
  const _Topic(this.topic);

  final HelpTopic topic;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(_forDevice(context, topic.title)),
    onTap: () => showHelpTopic(context, topic),
  );
}

/// The version of the app, and what its makers must or want to tell.
class _About extends StatelessWidget {
  const _About({required this.version});

  final String? version;

  static final _privacyPolicy = Uri.https(
    'qwerty7605.github.io',
    '/LockIn-Z/privacy.html',
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      children: [
        const SizedBox(height: 8),
        Text(['LockIn Z', ?version].join(' ')),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton(
              onPressed: () => tryOrTell(context, () async {
                if (!await launchUrl(
                  _privacyPolicy,
                  mode: LaunchMode.externalApplication,
                )) {
                  throw StateError('No browser took it');
                }
              }, "Couldn't open your browser."),
              child: const Text('Privacy policy'),
            ),
            TextButton(
              onPressed: () => showLicensePage(
                context: context,
                applicationName: 'LockIn Z',
                applicationVersion: version,
              ),
              child: const Text('Licenses'),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Shows how to do what [topic] is about, with a button that opens the part
/// of the app it's in, and one for when that didn't help.
Future<void> showHelpTopic(BuildContext context, HelpTopic topic) {
  closeKeyboard();
  final router = GoRouter.of(context);
  final screen = context;
  return showSheet<void>(
    context,
    builder: (context) {
      void open(String path) {
        Navigator.pop(context);
        router.push(path);
      }

      Future<void> openPractice() async {
        Navigator.pop(context);
        final id = await tryOrTell(
          screen,
          screen.read<PracticeNotebook>().idToOpen,
          "Couldn't make the notebook.",
        );
        if (id != null) unawaited(router.push(Routes.notebook(id)));
      }

      void openGuide() {
        Navigator.pop(context);
        unawaited(_showAround(screen));
      }

      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 16 + coveredBottom(context)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _forDevice(context, topic.title),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            for (final step in topic.steps)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: HelpStep(step),
              ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (topic.opens case final place?)
                  FilledButton.tonal(
                    onPressed: switch (_pathOf(place)) {
                      final path? => () => open(path),
                      null when place == HelpPlace.guide => openGuide,
                      null => openPractice,
                    },
                    child: Text('Open ${place.label}'),
                  ),
                OutlinedButton(
                  onPressed: () => open(Routes.reportPath),
                  child: const Text('Send feedback'),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

/// Leaves help for the home screen, where the guide starts.
Future<void> _showAround(BuildContext context) async {
  closeKeyboard();
  final router = GoRouter.of(context);
  final viewModel = context.read<HelpViewModel>();
  await tryOrTell(context, () async {
    await viewModel.startGuide();
    router.go(Routes.notebooks);
  }, "Couldn't start the guide.");
}

/// Null for what isn't a page: the notebook to try things in, which may have
/// to be made first, and the guide.
String? _pathOf(HelpPlace place) => switch (place) {
  HelpPlace.planner => Routes.plannerPath,
  HelpPlace.schedule => Routes.schedulePath,
  HelpPlace.flashcards => Routes.flashcardsPath,
  HelpPlace.studyTime => Routes.statsPath,
  HelpPlace.friends => Routes.friendsPath,
  HelpPlace.recentlyDeleted => Routes.binPath,
  HelpPlace.look => Routes.lookPath,
  HelpPlace.backup => Routes.backupPath,
  HelpPlace.storage => Routes.storagePath,
  HelpPlace.practice || HelpPlace.guide => null,
};

/// A paragraph of help, with the names between stars in bold.
class HelpStep extends StatelessWidget {
  const HelpStep(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        for (final (i, part) in _forDevice(context, text).split('*').indexed)
          TextSpan(
            text: part,
            style: i.isOdd
                ? const TextStyle(fontWeight: FontWeight.w600)
                : null,
          ),
      ],
    ),
    style: Theme.of(context).textTheme.bodyLarge,
  );
}

String _forDevice(BuildContext context, String text) {
  final words = text.replaceAll('{device}', deviceName(context));
  // Tablets always show the menu, with short names.
  return isTablet(context) ? besideMenuWords(words) : words;
}

/// The [text] of a help topic where the app's menu is always there: with the
/// short names that are in that, and without ☰, which isn't there then.
@visibleForTesting
String besideMenuWords(String text) => text.replaceAllMapped(
  RegExp(r'☰(?: →|, then) \*([^*]+)\*'),
  (path) {
    final name = path[1]!;
    final part = AppPart.values.where((part) => part.label == name).firstOrNull;
    return '*${part?.shortLabel ?? name}*';
  },
);

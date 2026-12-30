import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/services/friends_api.dart';
import '../../../domain/models/friend.dart';
import '../../core/ask.dart';
import '../../core/choice_bar.dart';
import '../../core/even.dart';
import '../../core/layout/window_size.dart';
import '../../core/menu_label.dart';
import '../../core/problem_text.dart';
import '../../core/screen_title.dart';
import '../../stats/view_models/study_stats_view_model.dart';
import '../view_models/friends_view_model.dart';
import 'name_fields.dart';

/// Study with friends: who's studying now, and everyone's study time.
class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    final viewModel = context.read<FriendsViewModel>();
    // No live connection while the app's out of sight.
    _lifecycle = AppLifecycleListener(
      onPause: viewModel.appPaused,
      onResume: viewModel.appResumed,
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<FriendsViewModel>();
    final me = viewModel.me;
    return Scaffold(
      appBar: AppBar(
        title: const ScreenTitle('Study with friends'),
        actions: [
          if (me != null) ...[
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(LucideIcons.refreshCw),
              onPressed: viewModel.refresh,
            ),
            PopupMenuButton<_Action>(
              tooltip: 'More options',
              onSelected: (action) => switch (action) {
                _Action.rename => _rename(context, viewModel, me),
                _Action.subject => viewModel.setSharesSubject(
                  !viewModel.sharesSubject,
                ),
                _Action.leave => _leave(context, viewModel),
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: _Action.rename,
                  child: MenuLabel(
                    LucideIcons.pencil,
                    'Change my name or code',
                  ),
                ),
                CheckedPopupMenuItem(
                  value: _Action.subject,
                  checked: viewModel.sharesSubject,
                  child: const Text('Show what I study'),
                ),
                const PopupMenuItem(
                  value: _Action.leave,
                  child: MenuLabel(LucideIcons.logOut, 'Stop sharing'),
                ),
              ],
            ),
          ],
        ],
        bottom: viewModel.isBusy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: switch ((viewModel.isLoading, me)) {
        (true, _) => const Center(child: CircularProgressIndicator()),
        (false, null) => const _Join(),
        (false, final FriendName me) => _Friends(me: me),
      },
    );
  }
}

enum _Action { rename, subject, leave }

Future<void> _rename(
  BuildContext context,
  FriendsViewModel viewModel,
  FriendName me, {
  StartIn startIn = StartIn.name,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final gotCode = await showDialog<bool>(
    context: context,
    builder: (context) => NameDialog(
      title: 'Change my name or code',
      confirm: 'Change',
      nameLabel: 'Name',
      name: me.name,
      codeLabel: 'Code',
      code: me.tag,
      codeHelp: '3 to 5 letters or numbers.',
      startIn: startIn,
      onSend: viewModel.rename,
    ),
  );
  if (gotCode == false) _tellOtherCode(messenger, viewModel);
}

/// Says the server didn't give the user the code they picked, as one from
/// before codes could be picked doesn't.
void _tellOtherCode(
  ScaffoldMessengerState messenger,
  FriendsViewModel viewModel,
) {
  final me = viewModel.me;
  if (me == null) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        "Picking your own code doesn't work yet. For now, friends add you "
        'with ${me.handle}.',
      ),
    ),
  );
}

Future<void> _leave(BuildContext context, FriendsViewModel viewModel) async {
  final confirmed = await ask(
    context,
    title: 'Stop sharing?',
    text:
        'Your name, code and friends are deleted from the server, so '
        'someone else can take your code. Your study time on this '
        '${deviceName(context)} stays, and you can join again later.',
    yes: 'Stop sharing',
  );
  if (!confirmed || !context.mounted) return;
  await _tryOrTell(context, viewModel.leave);
}

/// Runs [action], telling the user if it fails.
Future<void> _tryOrTell(
  BuildContext context,
  Future<void> Function() action, {
  String? done,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    if (done != null) {
      messenger.showSnackBar(SnackBar(content: Text(done)));
    }
  } on FriendsException catch (error) {
    messenger.showSnackBar(
      SnackBar(content: Text(friendsProblemText(error.problem))),
    );
  }
}

/// Picking a name and code to join with.
class _Join extends StatefulWidget {
  const _Join();

  @override
  State<_Join> createState() => _JoinState();
}

class _JoinState extends State<_Join> with SendsName {
  Future<void> _join() async {
    final viewModel = context.read<FriendsViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    final gotCode = await send(viewModel.join);
    if (gotCode == false) _tellOtherCode(messenger, viewModel);
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<FriendsViewModel>();
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24) + MediaQuery.paddingOf(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(
                LucideIcons.users,
                size: 48,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                'Study with friends',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text(
                'Pick a name and a code, like Mia#K27. Friends add you with '
                'both, and you accept. Then you see who is studying now and '
                'everyone\'s study time from the study timer.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Friends see your name and code, your study time, and what '
                'you study while the timer runs. Nothing from your notes.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 24),
              if (!viewModel.isSetUp)
                Text(
                  friendsProblemText(FriendsProblem.noServer),
                  textAlign: TextAlign.center,
                )
              else ...[
                NameFields(
                  name: name,
                  code: code,
                  nameLabel: 'Your name',
                  codeLabel: 'Your code',
                  codeHelp:
                      '3 to 5 letters or numbers. Leave it empty to get a '
                      'number.',
                  problem: problem,
                  onDone: _join,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: viewModel.isBusy ? null : _join,
                  child: const Text('Start'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The user's name, requests, and everyone's study time.
class _Friends extends StatelessWidget {
  const _Friends({required this.me});

  final FriendName me;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<FriendsViewModel>();
    final theme = Theme.of(context);
    final overview = viewModel.overview;
    final problem = viewModel.problem;
    return RefreshIndicator(
      onRefresh: viewModel.refresh,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 16) + rowMargins(context),
        children: [
          Card(
            margin: _sides,
            child: ListTile(
              contentPadding: rowWithButton,
              leading: const Icon(LucideIcons.badgeCheck),
              title: Text(me.name),
              subtitle: Text('Friends add you with ${me.handle}'),
              trailing: IconButton(
                tooltip: 'Copy your name and code',
                icon: const Icon(LucideIcons.copy),
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await Clipboard.setData(ClipboardData(text: me.handle));
                  messenger.showSnackBar(
                    SnackBar(content: Text('Copied ${me.handle}.')),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: _sides,
            child: EvenRow(
              children: [
                FilledButton.icon(
                  onPressed: viewModel.isBusy
                      ? null
                      : () => _addFriend(context),
                  icon: const Icon(LucideIcons.userPlus),
                  label: const Text('Add a friend'),
                ),
                // Later on, it's in the menu.
                if (me.hasGivenTag)
                  OutlinedButton.icon(
                    onPressed: viewModel.isBusy
                        ? null
                        : () => _rename(
                            context,
                            viewModel,
                            me,
                            startIn: StartIn.code,
                          ),
                    icon: const Icon(LucideIcons.pencil),
                    label: const Text('Pick my own code'),
                  ),
              ],
            ),
          ),
          if (problem != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: ProblemText(friendsProblemText(problem), isPage: true),
            ),
          if (overview != null && overview.incoming.isNotEmpty) ...[
            const _Heading('Friend requests'),
            for (final person in overview.incoming)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4) + _sides,
                // The answers go under a name too long to have beside them.
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(LucideIcons.userRound),
                        const SizedBox(width: 16),
                        // With the code, so a stranger with a friend's
                        // name can be told from the friend.
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                person.name,
                                style: theme.textTheme.bodyLarge,
                              ),
                              Text('#${person.tag}', style: _codeStyle(theme)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: () => _tryOrTell(
                            context,
                            () => viewModel.decline(person.id),
                          ),
                          child: const Text('Decline'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () => _tryOrTell(
                            context,
                            () => viewModel.accept(person.id),
                            done: '${person.name} is your friend now.',
                          ),
                          child: const Text('Accept'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
          if (overview != null && overview.outgoing.isNotEmpty) ...[
            const _Heading('Waiting for them to accept'),
            for (final person in overview.outgoing)
              ListTile(
                contentPadding: rowWithButton,
                leading: const Icon(LucideIcons.hourglass),
                title: Text(person.name),
                subtitle: Text('#${person.tag}'),
                trailing: TextButton(
                  onPressed: () =>
                      _tryOrTell(context, () => viewModel.decline(person.id)),
                  child: const Text('Cancel'),
                ),
              ),
          ],
          const SizedBox(height: 24),
          Padding(
            padding: _sides,
            child: ChoiceBar(
              choices: {
                for (final period in FriendsPeriod.values) period: period.label,
              },
              picked: viewModel.period,
              onPicked: viewModel.setPeriod,
            ),
          ),
          const SizedBox(height: 8),
          if (overview == null && problem == null)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            for (final (index, study) in viewModel.ranking.indexed)
              _StudyRow(place: index + 1, study: study),
            if (overview != null && overview.friends.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'No friends yet. Tap Add a friend and type their name and '
                  'code.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _addFriend(BuildContext context) async {
    final viewModel = context.read<FriendsViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    final friends = await showDialog<bool>(
      context: context,
      builder: (context) => NameDialog(
        title: 'Add a friend',
        confirm: 'Send request',
        nameLabel: "Friend's name",
        codeLabel: "Friend's code",
        codeHelp: 'They see both at the top of Study with friends.',
        onSend: viewModel.sendRequest,
      ),
    );
    if (friends == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          friends
              ? 'You are friends now.'
              : 'Request sent. They see it when they open Study with friends.',
        ),
      ),
    );
  }
}

/// The sides of what isn't a row, which has them of its own.
const _sides = EdgeInsets.symmetric(horizontal: 16);

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16) + _sides,
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

/// How a code beside or under a name looks.
TextStyle? _codeStyle(ThemeData theme) => theme.textTheme.bodyMedium?.copyWith(
  color: theme.colorScheme.onSurfaceVariant,
);

/// One person's place, name, whether they're studying, and time.
class _StudyRow extends StatelessWidget {
  const _StudyRow({required this.place, required this.study});

  final int place;
  final FriendStudy study;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<FriendsViewModel>();
    final theme = Theme.of(context);
    final isMe = viewModel.isMe(study);
    final studying = viewModel.isStudying(study);
    return ListTile(
      contentPadding: rowWithButton,
      leading: CircleAvatar(
        backgroundColor: isMe
            ? theme.colorScheme.primary
            : theme.colorScheme.surfaceContainerHighest,
        foregroundColor: isMe
            ? theme.colorScheme.onPrimary
            : theme.colorScheme.onSurface,
        child: Text('$place'),
      ),
      title: Text.rich(
        TextSpan(
          text: isMe ? '${study.who.name} (you)' : study.who.name,
          children: [
            if (viewModel.hasNamesake(study))
              TextSpan(text: '  #${study.who.tag}', style: _codeStyle(theme)),
          ],
        ),
      ),
      subtitle: studying
          ? Row(
              children: [
                Icon(
                  LucideIcons.circle,
                  size: 10,
                  color: Colors.green.shade600,
                  fill: 1,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    switch (study.subject) {
                      final subject? => 'Studying $subject now',
                      null => 'Studying now',
                    },
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            )
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            formatStudyTime(viewModel.secondsOf(study)),
            style: theme.textTheme.titleMedium,
          ),
          if (!isMe)
            PopupMenuButton<String>(
              tooltip: 'Options for ${study.who.name}',
              onSelected: (_) => _remove(context, viewModel),
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'remove',
                  child: MenuLabel(LucideIcons.userMinus, 'Remove friend'),
                ),
              ],
            )
          // The time stays in line with those of friends, who have a menu.
          else if (viewModel.ranking.length > 1)
            const SizedBox(width: kMinInteractiveDimension),
        ],
      ),
    );
  }

  Future<void> _remove(BuildContext context, FriendsViewModel viewModel) async {
    final sure = await ask(
      context,
      title: 'Remove ${study.who.name}?',
      text:
          "You don't see each other's study time any more. To be friends "
          'again, one of you sends a new request.',
      yes: 'Remove',
    );
    if (!sure || !context.mounted) return;
    await _tryOrTell(context, () => viewModel.remove(study.who.id));
  }
}

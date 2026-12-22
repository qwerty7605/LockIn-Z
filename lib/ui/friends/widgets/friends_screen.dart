import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/services/friends_api.dart';
import '../../../domain/models/friend.dart';
import '../../core/layout/window_size.dart';
import '../../core/menu_label.dart';
import '../../core/screen_title.dart';
import '../../stats/view_models/study_stats_view_model.dart';
import '../view_models/friends_view_model.dart';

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
                  child: MenuLabel(LucideIcons.pencil, 'Change my name'),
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
  FriendName me,
) async {
  final name = await showDialog<String>(
    context: context,
    builder: (context) => _TextDialog(
      title: 'Change my name',
      label: 'Name',
      initial: me.name,
      confirm: 'Change',
    ),
  );
  if (name == null || !context.mounted) return;
  await _tryOrTell(context, () => viewModel.rename(name));
}

Future<void> _leave(BuildContext context, FriendsViewModel viewModel) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Stop sharing?'),
      content: Text(
        'Your name, number and friends are deleted from the server. Your '
        'study time on this ${deviceName(context)} stays. You can join again '
        'later with a new number.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Stop sharing'),
        ),
      ],
    ),
  );
  if (!(confirmed ?? false) || !context.mounted) return;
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

/// Picking a name to join with.
class _Join extends StatefulWidget {
  const _Join();

  @override
  State<_Join> createState() => _JoinState();
}

class _JoinState extends State<_Join> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final viewModel = context.read<FriendsViewModel>();
    if (_name.text.trim().isEmpty) return;
    await _tryOrTell(context, () => viewModel.join(_name.text));
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<FriendsViewModel>();
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(24),
          children: [
            Icon(LucideIcons.users, size: 48, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              'Study with friends',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text(
              'Pick a name and you get a number, like Mia#4821. Friends add '
              'you with both, and you accept. Then you see who is studying '
              'now and everyone\'s study time from the study timer.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Only your name, whether the timer is running, and your study '
              'time are shared, and only with friends you accept. Nothing '
              'from your notes.',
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
              TextField(
                controller: _name,
                maxLength: 24,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Your name',
                  hintText: 'Such as Mia',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _join(),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: viewModel.isBusy ? null : _join,
                child: const Text('Start'),
              ),
            ],
          ],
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
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(LucideIcons.badgeCheck),
              title: Text('You are ${me.handle}'),
              subtitle: const Text('Give friends this name and number.'),
              trailing: IconButton(
                tooltip: 'Copy',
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
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: viewModel.isBusy ? null : () => _addFriend(context),
              icon: const Icon(LucideIcons.userPlus),
              label: const Text('Add a friend'),
            ),
          ),
          if (problem != null) ...[
            const SizedBox(height: 12),
            Text(
              friendsProblemText(problem),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ],
          if (overview != null && overview.incoming.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Friend requests', style: theme.textTheme.titleMedium),
            for (final person in overview.incoming)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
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
                        Flexible(
                          child: Text(
                            person.handle,
                            style: theme.textTheme.bodyLarge,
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
            const SizedBox(height: 16),
            Text(
              'Waiting for them to accept',
              style: theme.textTheme.titleMedium,
            ),
            for (final person in overview.outgoing)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(LucideIcons.hourglass),
                title: Text(person.handle),
                trailing: TextButton(
                  onPressed: () =>
                      _tryOrTell(context, () => viewModel.decline(person.id)),
                  child: const Text('Cancel'),
                ),
              ),
          ],
          const SizedBox(height: 24),
          Center(
            child: SegmentedButton<FriendsPeriod>(
              segments: [
                for (final period in FriendsPeriod.values)
                  ButtonSegment(value: period, label: Text(period.label)),
              ],
              selected: {viewModel.period},
              onSelectionChanged: (picked) =>
                  viewModel.setPeriod(picked.single),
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
                  'number.',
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
    final handle = await showDialog<String>(
      context: context,
      builder: (context) => const _TextDialog(
        title: 'Add a friend',
        label: 'Name and number',
        hint: 'Such as Mia#4821',
        confirm: 'Send request',
      ),
    );
    if (handle == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final friends = await viewModel.sendRequest(handle);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            friends
                ? 'You are friends now.'
                : 'Request sent. They see it when they open Study with '
                      'friends.',
          ),
        ),
      );
    } on FriendsException catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(friendsProblemText(error.problem))),
      );
    }
  }
}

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
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: isMe
            ? theme.colorScheme.primary
            : theme.colorScheme.surfaceContainerHighest,
        foregroundColor: isMe
            ? theme.colorScheme.onPrimary
            : theme.colorScheme.onSurface,
        child: Text('$place'),
      ),
      title: Text(isMe ? '${study.who.handle} (you)' : study.who.handle),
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
              onSelected: (_) =>
                  _tryOrTell(context, () => viewModel.remove(study.who.id)),
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'remove',
                  child: MenuLabel(LucideIcons.userMinus, 'Remove friend'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Asks for one line of text.
class _TextDialog extends StatefulWidget {
  const _TextDialog({
    required this.title,
    required this.label,
    required this.confirm,
    this.initial = '',
    this.hint,
  });

  final String title;
  final String label;
  final String confirm;
  final String initial;
  final String? hint;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    if (_text.text.trim().isEmpty) return;
    Navigator.pop(context, _text.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _text,
        autofocus: true,
        decoration: InputDecoration(
          labelText: widget.label,
          hintText: widget.hint,
        ),
        onSubmitted: (_) => _done(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _done, child: Text(widget.confirm)),
      ],
    );
  }
}

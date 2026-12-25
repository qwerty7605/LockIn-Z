import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/app_lock.dart';
import '../../core/layout/window_size.dart';
import '../view_models/app_lock_view_model.dart';

/// Has the user lock the app, and pick when it locks.
Future<void> showAppLockSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const _AppLockSheet(),
    );

class _AppLockSheet extends StatefulWidget {
  const _AppLockSheet();

  @override
  State<_AppLockSheet> createState() => _AppLockSheetState();
}

class _AppLockSheetState extends State<_AppLockSheet> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    final viewModel = context.read<AppLockViewModel>();
    unawaited(viewModel.checkPhone());
    // They may come back from setting one.
    _lifecycle = AppLifecycleListener(onResume: viewModel.checkPhone);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  static String _nameOf(Duration after) => switch (after.inMinutes) {
    0 => 'Right away',
    1 => 'After 1 minute',
    final minutes => 'After $minutes minutes',
  };

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AppLockViewModel>();
    final lock = viewModel.lock;
    final theme = Theme.of(context);
    final phone = deviceName(context);
    final gray = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('App lock', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Lock LockIn Z'),
              subtitle: Text(
                'It opens with the fingerprint, face or PIN that unlocks your '
                '$phone.',
              ),
              value: lock.isOn,
              onChanged:
                  viewModel.isAsking || !(lock.isOn || viewModel.hasPhoneLock)
                  ? null
                  : viewModel.setOn,
            ),
            if (!viewModel.hasPhoneLock) ...[
              const SizedBox(height: 8),
              Text(
                lock.isOn
                    ? 'Your $phone has no screen lock anymore, so LockIn Z '
                          'opens without asking. Set one, and it asks again.'
                    : 'Your $phone has no screen lock yet. Set one there '
                          'first, and LockIn Z can use it too.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.tonalIcon(
                  icon: const Icon(LucideIcons.settings),
                  label: const Text('Set a screen lock'),
                  onPressed: viewModel.openPhoneSettings,
                ),
              ),
            ],
            if (lock.isOn) ...[
              const SizedBox(height: 12),
              Text(
                'Lock it when I leave the app',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final after in AppLock.times)
                    ChoiceChip(
                      label: Text(_nameOf(after)),
                      selected: lock.after == after,
                      onSelected: viewModel.isAsking
                          ? null
                          : (_) => viewModel.setAfter(after),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hide my notes in recent apps'),
                subtitle: const Text(
                  'The list of open apps shows LockIn Z as an empty page.',
                ),
                value: lock.hidesNotes,
                onChanged: viewModel.setHidesNotes,
              ),
              const SizedBox(height: 8),
              Text(
                'Reminders, alarms and home screen widgets still show. The '
                'copies of your files in the LockIn Z folder in Documents '
                "aren't locked.",
                style: gray,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/repositories/ai_repository.dart';
import '../ui/help/view_models/help_view_model.dart';
import '../ui/help/view_models/report_view_model.dart';
import '../ui/help/widgets/help_screen.dart';
import '../ui/help/widgets/report_screen.dart';
import '../ui/look/widgets/look_screen.dart';
import '../ui/flashcards/view_models/flashcards_view_model.dart';
import '../ui/flashcards/widgets/flashcards_screen.dart';
import '../ui/friends/view_models/friends_view_model.dart';
import '../ui/friends/widgets/friends_screen.dart';
import '../ui/stats/view_models/study_stats_view_model.dart';
import '../ui/stats/widgets/study_stats_screen.dart';
import '../ui/bin/view_models/bin_view_model.dart';
import '../ui/bin/widgets/bin_screen.dart';
import '../ui/planner/view_models/planner_view_model.dart';
import '../ui/planner/widgets/planner_screen.dart';
import '../ui/plans/view_models/plans_view_model.dart';
import '../ui/plans/widgets/plans_screen.dart';
import '../ui/schedule/view_models/schedule_view_model.dart';
import '../ui/schedule/widgets/schedule_screen.dart';
import '../ui/ai/view_models/ai_usage_view_model.dart';
import '../ui/ai/widgets/ai_usage_screen.dart';
import '../ui/backup/view_models/backup_view_model.dart';
import '../ui/backup/view_models/drive_backup_view_model.dart';
import '../ui/backup/view_models/drive_restore_view_model.dart';
import '../ui/backup/view_models/phone_restore_view_model.dart';
import '../ui/backup/widgets/backup_screen.dart';
import '../ui/backup/widgets/drive_backup_screen.dart';
import '../ui/backup/widgets/drive_restore_screen.dart';
import '../ui/backup/widgets/phone_restore_screen.dart';
import '../ui/browser/view_models/browser_view_model.dart';
import '../ui/editor/view_models/editor_view_model.dart';
import '../ui/editor/view_models/side_by_side_view_model.dart';
import '../ui/editor/widgets/editor_screen.dart';
import '../ui/editor/widgets/side_by_side_screen.dart';
import '../ui/notebooks/view_models/notebook_list_view_model.dart';
import '../ui/notebooks/widgets/notebook_list_screen.dart';
import '../ui/permissions/view_models/permissions_view_model.dart';
import '../ui/permissions/widgets/permissions_screen.dart';
import '../ui/scan/view_models/scan_view_model.dart';
import '../ui/scan/widgets/scan_screen.dart';
import '../ui/settings/view_models/settings_view_model.dart';
import '../ui/settings/widgets/settings_screen.dart';
import '../ui/storage/view_models/storage_view_model.dart';
import '../ui/storage/widgets/storage_screen.dart';
import '../ui/study/view_models/study_view_model.dart';
import '../ui/study/widgets/study_screen.dart';
import '../ui/timer/view_models/study_timer_view_model.dart';
import '../ui/timer/widgets/focus_screen.dart';
import '../ui/versions/view_models/version_history_view_model.dart';
import '../ui/versions/widgets/version_history_screen.dart';
import 'routes.dart';

/// The index of the page a link to a notebook opens it at; null for its
/// first.
int? _pageIn(GoRouterState state) =>
    int.tryParse(state.uri.queryParameters['page'] ?? '');

/// The editor of the notebook [notebookId], opened at the page with index
/// [page], or its first, with the words [find] marked if there are any, and
/// what it works with.
Widget _editor(String notebookId, {int? page, String? find}) => MultiProvider(
  providers: [
    ChangeNotifierProvider(
      create: (context) => EditorViewModel(
        notebookRepository: context.read(),
        pageRepository: context.read(),
        pdfRepository: context.read(),
        recordingRepository: context.read(),
        imageRepository: context.read(),
        photoRepository: context.read(),
        scanRepository: context.read(),
        clipRepository: context.read(),
        stickerRepository: context.read(),
        fontRepository: context.read(),
        handwritingRepository: context.read(),
        settingsRepository: context.read(),
        versionRepository: context.read(),
        undoRepository: context.read(),
        plannerRepository: context.read(),
        phoneCalendarRepository: context.read(),
        reminderRepository: context.read(),
        subjectRepository: context.read(),
        writingSound: context.read(),
        designRepository: context.read(),
        openedFileRepository: context.read(),
        notebookFileRepository: context.read(),
        phoneRegion: context.read(),
        notebookId: notebookId,
        openAt: page,
      ),
    ),
    // Made when web search first opens; its website stays until
    // the notebook closes.
    ChangeNotifierProvider(
      create: (context) => BrowserViewModel(
        settingsRepository: context.read(),
        imageRepository: context.read(),
      ),
    ),
  ],
  child: EditorScreen(initialPage: page, find: find ?? ''),
);

/// Builds the app's router. Create it once and keep it for the app's lifetime.
GoRouter createRouter() => GoRouter(
  initialLocation: Routes.notebooks,
  routes: [
    GoRoute(
      path: Routes.notebooks,
      builder: (context, state) => ChangeNotifierProvider(
        create: (context) => NotebookListViewModel(
          notebookRepository: context.read(),
          pdfRepository: context.read(),
          recordingRepository: context.read(),
          imageRepository: context.read(),
          notebookFileRepository: context.read(),
          openedFileRepository: context.read(),
          settingsRepository: context.read(),
          plannerRepository: context.read(),
          reminderRepository: context.read(),
          driveBackupRepository: context.read(),
          phoneFolderRepository: context.read(),
          phoneBackupRepository: context.read(),
          searchRepository: context.read(),
          coverRepository: context.read(),
          schedulePhotoRepository: context.read(),
          designRepository: context.read(),
          scanRepository: context.read(),
          notebookPdf: context.read(),
          practiceNotebook: context.read(),
        ),
        child: const NotebookListScreen(),
      ),
      routes: [
        GoRoute(
          path: Routes.editor,
          builder: (context, state) {
            final open = Routes.notebooksFrom(
              state.pathParameters['id']!,
              state.uri,
            );
            return ChangeNotifierProvider(
              create: (context) => SideBySideViewModel(
                notebookRepository: context.read(),
                settingsRepository: context.read(),
                openedFileRepository: context.read(),
              ),
              child: SideBySideScreen(
                notebooks: open,
                editor: (id) => id == open.first
                    ? _editor(
                        id,
                        page: _pageIn(state),
                        find: state.uri.queryParameters['find'],
                      )
                    : _editor(id),
              ),
            );
          },
          routes: [
            GoRoute(
              path: Routes.study,
              builder: (context, state) => ChangeNotifierProvider(
                create: (context) => StudyViewModel(
                  studyRepository: context.read(),
                  aiRepository: context.read(),
                  planRepository: context.read(),
                  settingsRepository: context.read(),
                  notebookRepository: context.read(),
                  notebookId: state.pathParameters['id']!,
                ),
                child: StudyScreen(
                  firstTab: state.uri.queryParameters['show'] == 'flashcards'
                      ? StudyTab.flashcards
                      : StudyTab.summary,
                ),
              ),
            ),
            GoRoute(
              path: Routes.versions,
              builder: (context, state) => ChangeNotifierProvider(
                create: (context) => VersionHistoryViewModel(
                  versionRepository: context.read(),
                  settingsRepository: context.read(),
                  notebookId: state.pathParameters['id']!,
                ),
                child: const VersionHistoryScreen(),
              ),
            ),
          ],
        ),
        GoRoute(
          path: Routes.permissions,
          builder: (context, state) => ChangeNotifierProvider(
            create: (context) => PermissionsViewModel(
              recordingRepository: context.read(),
              phoneFolderRepository: context.read(),
              settingsRepository: context.read(),
            ),
            child: const PermissionsScreen(),
          ),
        ),
        GoRoute(
          path: Routes.scan,
          builder: (context, state) => ChangeNotifierProvider(
            create: (context) => ScanViewModel(
              scanRepository: context.read(),
              notebookRepository: context.read(),
              settingsRepository: context.read(),
            ),
            child: const ScanScreen(),
          ),
        ),
        GoRoute(
          path: Routes.bin,
          builder: (context, state) => ChangeNotifierProvider(
            create: (context) => BinViewModel(
              notebookRepository: context.read(),
              settingsRepository: context.read(),
              pdfRepository: context.read(),
              recordingRepository: context.read(),
              imageRepository: context.read(),
            ),
            child: const BinScreen(),
          ),
        ),
        GoRoute(
          path: Routes.planner,
          builder: (context, state) => ChangeNotifierProvider(
            create: (context) => PlannerViewModel(
              plannerRepository: context.read(),
              notebookRepository: context.read(),
              reminderRepository: context.read(),
              subjectRepository: context.read(),
              phoneCalendarRepository: context.read(),
              phoneRegion: context.read(),
              // From a planner notebook's page, or a reminder.
              day: DateTime.tryParse(state.uri.queryParameters['day'] ?? ''),
            ),
            child: const PlannerScreen(),
          ),
        ),
        GoRoute(
          path: Routes.friends,
          builder: (context, state) => ChangeNotifierProvider(
            create: (context) =>
                FriendsViewModel(friendsRepository: context.read()),
            child: const FriendsScreen(),
          ),
        ),
        GoRoute(
          path: Routes.schedule,
          builder: (context, state) => ChangeNotifierProvider(
            create: (context) => ScheduleViewModel(
              scheduleRepository: context.read(),
              plannerRepository: context.read(),
              reminderRepository: context.read(),
              photoRepository: context.read(),
              fontRepository: context.read(),
              wallpapers: context.read(),
            ),
            child: const ScheduleScreen(),
          ),
        ),
        GoRoute(
          path: Routes.flashcards,
          builder: (context, state) => ChangeNotifierProvider(
            create: (context) => FlashcardsViewModel(
              studyRepository: context.read(),
              settingsRepository: context.read(),
            ),
            child: const FlashcardsScreen(),
          ),
        ),
        GoRoute(
          path: Routes.stats,
          builder: (context, state) => ChangeNotifierProvider(
            create: (context) => StudyStatsViewModel(
              settingsRepository: context.read(),
              subjectRepository: context.read(),
            ),
            child: const StudyStatsScreen(),
          ),
        ),
        GoRoute(
          path: Routes.help,
          builder: (context, state) => ChangeNotifierProvider(
            create: (context) => HelpViewModel(
              settingsRepository: context.read(),
              problemRepository: context.read(),
            ),
            child: const HelpScreen(),
          ),
        ),
        GoRoute(
          path: Routes.report,
          builder: (context, state) => ChangeNotifierProvider(
            create: (context) =>
                ReportViewModel(problemRepository: context.read()),
            child: const ReportScreen(),
          ),
        ),
        GoRoute(
          path: Routes.focus,
          builder: (context, state) => ChangeNotifierProvider(
            create: (context) => StudyTimerViewModel(
              settingsRepository: context.read(),
              reminderRepository: context.read(),
              subjectRepository: context.read(),
              soundRepository: context.read(),
              ownSoundRepository: context.read(),
            ),
            child: const FocusScreen(),
          ),
        ),
        GoRoute(
          path: Routes.settings,
          builder: (context, state) => ChangeNotifierProvider(
            create: (context) =>
                SettingsViewModel(phoneBackupRepository: context.read()),
            child: const SettingsScreen(),
          ),
          routes: [
            // Its view model is the whole app's, made above the router.
            GoRoute(
              path: Routes.look,
              builder: (context, state) => const LookScreen(),
            ),
            GoRoute(
              path: Routes.backup,
              builder: (context, state) => ChangeNotifierProvider(
                create: (context) => BackupViewModel(
                  phoneBackupRepository: context.read(),
                  phoneFolderRepository: context.read(),
                  notebookFileRepository: context.read(),
                  recordingRepository: context.read(),
                  settingsRepository: context.read(),
                  coverRepository: context.read(),
                  schedulePhotoRepository: context.read(),
                ),
                child: const BackupScreen(),
              ),
              routes: [
                GoRoute(
                  path: Routes.phoneRestore,
                  builder: (context, state) => ChangeNotifierProvider(
                    create: (context) => PhoneRestoreViewModel(
                      phoneBackupRepository: context.read(),
                      coverRepository: context.read(),
                      schedulePhotoRepository: context.read(),
                      settingsRepository: context.read(),
                      plannerRepository: context.read(),
                      reminderRepository: context.read(),
                      pdfRepository: context.read(),
                      recordingRepository: context.read(),
                      imageRepository: context.read(),
                      picksFolder: state.uri.queryParameters.containsKey(
                        'pick',
                      ),
                    ),
                    child: const PhoneRestoreScreen(),
                  ),
                ),
                GoRoute(
                  path: Routes.driveBackup,
                  builder: (context, state) => ChangeNotifierProvider(
                    create: (context) => DriveBackupViewModel(
                      coverRepository: context.read(),
                      schedulePhotoRepository: context.read(),
                      driveBackupRepository: context.read(),
                      settingsRepository: context.read(),
                    ),
                    child: const DriveBackupScreen(),
                  ),
                  routes: [
                    GoRoute(
                      path: Routes.driveRestore,
                      builder: (context, state) => ChangeNotifierProvider(
                        create: (context) => DriveRestoreViewModel(
                          coverRepository: context.read(),
                          schedulePhotoRepository: context.read(),
                          driveBackupRepository: context.read(),
                          settingsRepository: context.read(),
                          plannerRepository: context.read(),
                          reminderRepository: context.read(),
                          pdfRepository: context.read(),
                          recordingRepository: context.read(),
                          imageRepository: context.read(),
                        ),
                        child: const DriveRestoreScreen(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            GoRoute(
              path: Routes.storage,
              builder: (context, state) => ChangeNotifierProvider(
                create: (context) => StorageViewModel(
                  storageRepository: context.read(),
                  versionRepository: context.read(),
                  pdfRepository: context.read(),
                  recordingRepository: context.read(),
                  imageRepository: context.read(),
                ),
                child: const StorageScreen(),
              ),
            ),
            GoRoute(
              path: Routes.ai,
              // Nobody else needs to know what the AI costs.
              redirect: (context, state) =>
                  context.read<AiRepository>().showsCosts
                  ? null
                  : Routes.settingsPath,
              builder: (context, state) => ChangeNotifierProvider(
                create: (context) =>
                    AiUsageViewModel(aiRepository: context.read()),
                child: const AiUsageScreen(),
              ),
            ),
            GoRoute(
              path: Routes.plans,
              builder: (context, state) => ChangeNotifierProvider(
                create: (context) =>
                    PlansViewModel(planRepository: context.read()),
                child: const PlansScreen(),
              ),
            ),
          ],
        ),
      ],
    ),
  ],
);

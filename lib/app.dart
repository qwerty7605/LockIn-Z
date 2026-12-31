import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'data/repositories/flashcard_reminder_repository.dart';
import 'data/repositories/home_widget_repository.dart';
import 'data/repositories/pdf_repository.dart';
import 'data/repositories/notebook_repository.dart';
import 'data/repositories/photo_repository.dart';
import 'data/repositories/reminder_repository.dart';
import 'data/repositories/scan_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'data/services/phone_keyboard.dart';
import 'data/services/phone_lock.dart';
import 'domain/models/app_lock.dart';
import 'domain/models/app_look.dart';
import 'domain/models/reminder_place.dart';
import 'routing/router.dart';
import 'routing/routes.dart';
import 'ui/app_lock/view_models/app_lock_view_model.dart';
import 'ui/app_lock/widgets/app_lock_gate.dart';
import 'ui/calculator/view_models/calculator_view_model.dart';
import 'ui/calculator/widgets/calculator_window.dart';
import 'ui/core/finger_keyboard.dart';
import 'ui/core/themes/app_theme.dart';
import 'ui/core/try_or_tell.dart';
import 'ui/look/view_models/look_view_model.dart';
import 'ui/settings/view_models/settings_view_model.dart';
import 'ui/timer/view_models/study_sounds_view_model.dart';

/// The root widget: theme and navigation for the whole app.
class LockInZApp extends StatefulWidget {
  const LockInZApp({
    super.key,
    this.look = const AppLook(),
    this.lock = const AppLock(),
    this.phoneLock = const PhoneLock(),
    this.phoneKeyboard = const PhoneKeyboard(),
  });

  /// The look the app starts with, read before it shows, so a dark look
  /// doesn't start light.
  final AppLook look;

  /// How the user has the app locked, read before it shows too, so that
  /// nothing of theirs does.
  final AppLock lock;
  final PhoneLock phoneLock;
  final PhoneKeyboard phoneKeyboard;

  @override
  State<LockInZApp> createState() => _LockInZAppState();
}

class _LockInZAppState extends State<LockInZApp> with WidgetsBindingObserver {
  // Created once, so rebuilding the app never resets navigation.
  late final GoRouter _router = createRouter();
  late final AppLifecycleListener _lifecycle;
  late final AppLockViewModel _appLock;
  late final CalculatorViewModel _calculator;

  /// Whether Back has somewhere to go on the screen shown, rather than out of
  /// the app.
  bool _screenGoesBack = false;
  StreamSubscription<Uri>? _widgetLinks;
  StreamSubscription<ReminderPlace>? _reminderTaps;

  @override
  void initState() {
    super.initState();
    _appLock = AppLockViewModel(
      settingsRepository: context.read(),
      phoneLock: widget.phoneLock,
      lock: widget.lock,
    );
    _calculator = CalculatorViewModel(settingsRepository: context.read())
      ..addListener(_tellAboutBack);
    // Before the router does the same: whoever comes first is asked first.
    WidgetsBinding.instance.addObserver(this);
    _lifecycle = AppLifecycleListener(
      // The timer widget's button may have changed the timer meanwhile.
      onResume: () => context.read<SettingsRepository>().reread(),
      // Android may close it any time from here on.
      onHide: () =>
          unawaited(context.read<FlashcardReminderRepository>().finish()),
      onStateChange: (state) => context.read<PdfRepository>().appInFront =
          state == AppLifecycleState.resumed,
    );
    _widgetLinks = context.read<HomeWidgetRepository>().opened.listen(
      _openFromWidget,
      onError: (Object error, StackTrace stackTrace) =>
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stackTrace,
              library: 'home screen widgets',
            ),
          ),
    );
    _reminderTaps = context.read<ReminderRepository>().opened.listen(
      _openFromReminder,
    );
    unawaited(_openLostPhoto());
    unawaited(
      context
          .read<SettingsRepository>()
          .noteFirstDay(DateTime.now())
          .catchError(reportError),
    );
  }

  /// Has Back leave a locked app, and not the screens under the lock. From
  /// Android 13 on, AppLock.kt does. Otherwise it closes the calculator, if
  /// that was touched last.
  @override
  Future<bool> didPopRoute() async {
    if (!_appLock.isLocked) return _calculator.goBack();
    await _appLock.leave();
    return true;
  }

  /// Notes whether the screen shown goes back by itself.
  bool _onNavigation(NavigationNotification notification) {
    _screenGoesBack = notification.canHandlePop;
    _tellAboutBack();
    return true;
  }

  /// Has Android ask the app about Back, rather than leave it, while there's
  /// something here for it to do.
  void _tellAboutBack() {
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == null || state == AppLifecycleState.detached) return;
    unawaited(
      SystemNavigator.setFrameworkHandlesBack(
        _screenGoesBack || _calculator.isOpen,
      ),
    );
  }

  /// Goes back to where a photo was taken, if Android closed the app to give
  /// the camera its memory: the notebook it was for, which then shows it, or
  /// the pages photographed in one go, also if the app was closed some other
  /// way before they were in a notebook.
  Future<void> _openLostPhoto() async {
    try {
      if (await _openScan()) return;
      if (!mounted) return;
      final notebookId = await context
          .read<PhotoRepository>()
          .notebookOfLostPhoto();
      if (notebookId != null && mounted) {
        _router.go(Routes.notebook(notebookId));
      }
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'photos',
        ),
      );
    }
  }

  /// Goes on with the pages photographed before, if there are any. Returns
  /// whether there are.
  Future<bool> _openScan() async {
    final scans = context.read<ScanRepository>();
    final notebooks = context.read<NotebookRepository>();
    final scan = await scans.current();
    if (scan == null || !scan.isUnderWay) return false;
    if (scan.notebookId case final notebookId?) {
      if (await notebooks.hasNotebook(notebookId)) {
        if (mounted) _router.go(Routes.notebook(notebookId));
        return true;
      }
      // The notebook is gone, so they get one of their own.
      await scans.start();
    }
    if (mounted) unawaited(_router.push(Routes.scanPath));
    return true;
  }

  /// Goes where a home screen widget was tapped: the timer's opens the
  /// focus view, the exam countdown's the planner.
  void _openFromWidget(Uri uri) {
    switch (uri.host) {
      case 'focus':
        unawaited(_router.push(Routes.focusPath));
      case 'planner':
        _router.go(Routes.plannerPath);
    }
  }

  /// Goes where a tapped reminder leads, over what's open: a recording there
  /// goes on.
  void _openFromReminder(ReminderPlace place) {
    final (path, isThere) = switch (place) {
      DueFlashcards() => (
        Routes.flashcardsPath,
        _router.state.uri.path == Routes.flashcardsPath,
      ),
      PlannerDay(:final day) => (Routes.plannerOn(day), false),
    };
    if (isThere) return;
    // The planner may show another day. One is enough, unless something is
    // being written over it, which would go with it.
    if (_router.state.uri.path == Routes.plannerPath &&
        place is PlannerDay &&
        !_isSomethingOver) {
      unawaited(_router.pushReplacement(path));
    } else {
      unawaited(_router.push(path));
    }
  }

  /// Whether a form, a menu or the like is open over the screen.
  bool get _isSomethingOver {
    Route<Object?>? top;
    _router.routerDelegate.navigatorKey.currentState?.popUntil((route) {
      top = route;
      // Nothing is popped.
      return true;
    });
    return top?.settings is! Page;
  }

  @override
  void dispose() {
    unawaited(_widgetLinks?.cancel());
    unawaited(_reminderTaps?.cancel());
    WidgetsBinding.instance.removeObserver(this);
    _lifecycle.dispose();
    _router.dispose();
    _appLock.dispose();
    _calculator.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (context) => LookViewModel(
            settingsRepository: context.read(),
            look: widget.look,
          ),
        ),
        // The menu says at once whether the last backup failed.
        ChangeNotifierProvider(
          lazy: false,
          create: (context) =>
              SettingsViewModel(phoneBackupRepository: context.read()),
        ),
        ChangeNotifierProvider.value(value: _appLock),
        ChangeNotifierProvider.value(value: _calculator),
        // Plays calm sounds while focus runs, whichever screen shows.
        ChangeNotifierProvider(
          lazy: false,
          create: (context) => StudySoundsViewModel(
            settingsRepository: context.read(),
            soundRepository: context.read(),
          ),
        ),
      ],
      child: Consumer<LookViewModel>(
        builder: (context, viewModel, _) {
          final look = viewModel.look;
          return MaterialApp.router(
            title: 'LockIn Z',
            debugShowCheckedModeBanner: false,
            // Light unless the user picks dark, even when the phone is
            // dark: the owner wants a white, bright app.
            theme: AppTheme.of(look, Brightness.light),
            darkTheme: AppTheme.of(look, Brightness.dark),
            themeMode: switch (look.dark) {
              DarkLook.never => ThemeMode.light,
              DarkLook.always => ThemeMode.dark,
              DarkLook.withPhone => ThemeMode.system,
            },
            builder: (context, child) {
              final colors = Theme.of(context).colorScheme;
              final phone = MediaQuery.textScalerOf(context);
              return AnnotatedRegion(
                // The phone's own buttons below, if it shows them, are light
                // or dark as the app is. Screens' top bars mind those above.
                value: SystemUiOverlayStyle(
                  systemNavigationBarColor: colors.surface,
                  systemNavigationBarIconBrightness:
                      colors.brightness == Brightness.dark
                      ? Brightness.light
                      : Brightness.dark,
                ),
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    // Words as big as the user picked, on top of the phone's
                    // size.
                    textScaler: look.wordSize == 1
                        ? phone
                        : TextScaler.linear(
                            phone.scale(14) / 14 * look.wordSize,
                          ),
                  ),
                  child: FingerKeyboard(
                    keyboard: widget.phoneKeyboard,
                    child: AppLockGate(child: CalculatorLayer(child: child!)),
                  ),
                ),
              );
            },
            onNavigationNotification: _onNavigation,
            routerConfig: _router,
          );
        },
      ),
    );
  }
}

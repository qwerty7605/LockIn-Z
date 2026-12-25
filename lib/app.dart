import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'data/repositories/home_widget_repository.dart';
import 'data/repositories/pdf_repository.dart';
import 'data/repositories/notebook_repository.dart';
import 'data/repositories/photo_repository.dart';
import 'data/repositories/scan_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'domain/models/app_look.dart';
import 'routing/router.dart';
import 'routing/routes.dart';
import 'ui/core/themes/app_theme.dart';
import 'ui/look/view_models/look_view_model.dart';
import 'ui/timer/view_models/study_sounds_view_model.dart';

/// The root widget: theme and navigation for the whole app.
class LockInZApp extends StatefulWidget {
  const LockInZApp({super.key, this.look = const AppLook()});

  /// The look the app starts with, read before it shows, so a dark look
  /// doesn't start light.
  final AppLook look;

  @override
  State<LockInZApp> createState() => _LockInZAppState();
}

class _LockInZAppState extends State<LockInZApp> {
  // Created once, so rebuilding the app never resets navigation.
  late final GoRouter _router = createRouter();
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<Uri>? _widgetLinks;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      // The timer widget's button may have changed the timer meanwhile.
      onResume: () => context.read<SettingsRepository>().reread(),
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
    unawaited(_openLostPhoto());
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

  @override
  void dispose() {
    unawaited(_widgetLinks?.cancel());
    _lifecycle.dispose();
    _router.dispose();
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
                  child: child!,
                ),
              );
            },
            routerConfig: _router,
          );
        },
      ),
    );
  }
}

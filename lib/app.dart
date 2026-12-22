import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'domain/models/app_look.dart';
import 'routing/router.dart';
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

  @override
  void dispose() {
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
            // Words as big as the user picked, on top of the phone's size.
            builder: (context, child) {
              if (look.wordSize == 1) return child!;
              final phone = MediaQuery.textScalerOf(context);
              return MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(
                    phone.scale(14) / 14 * look.wordSize,
                  ),
                ),
                child: child!,
              );
            },
            routerConfig: _router,
          );
        },
      ),
    );
  }
}

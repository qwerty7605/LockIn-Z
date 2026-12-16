import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'routing/router.dart';
import 'ui/core/themes/app_theme.dart';

/// The root widget: theme and navigation for the whole app.
class LockInZApp extends StatefulWidget {
  const LockInZApp({super.key});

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
    return MaterialApp.router(
      title: 'Lock In Z',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      routerConfig: _router,
    );
  }
}

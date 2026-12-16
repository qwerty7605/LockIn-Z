import 'package:go_router/go_router.dart';

import '../ui/notebooks/widgets/notebook_list_screen.dart';
import 'routes.dart';

/// Builds the app's router. Create it once and keep it for the app's lifetime.
GoRouter createRouter() => GoRouter(
  initialLocation: Routes.notebooks,
  routes: [
    GoRoute(
      path: Routes.notebooks,
      builder: (context, state) => const NotebookListScreen(),
    ),
  ],
);

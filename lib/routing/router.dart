import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../ui/notebooks/view_models/notebook_list_view_model.dart';
import '../ui/notebooks/widgets/notebook_list_screen.dart';
import 'routes.dart';

/// Builds the app's router. Create it once and keep it for the app's lifetime.
GoRouter createRouter() => GoRouter(
  initialLocation: Routes.notebooks,
  routes: [
    GoRoute(
      path: Routes.notebooks,
      builder: (context, state) => ChangeNotifierProvider(
        create: (context) => NotebookListViewModel(context.read()),
        child: const NotebookListScreen(),
      ),
    ),
  ],
);

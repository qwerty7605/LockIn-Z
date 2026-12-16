import 'package:material_ui/material_ui.dart';

/// Home screen that lists the user's notebooks.
class NotebookListScreen extends StatelessWidget {
  const NotebookListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Lock In Z')),
      body: Center(
        child: Text('No notebooks yet', style: theme.textTheme.titleLarge),
      ),
    );
  }
}

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/ai_repository.dart';
import '../../core/ai_text.dart';
import '../view_models/ai_settings_view_model.dart';

/// The user's OpenAI key, the model the study tools use, and how much
/// they've used.
class AiSettingsScreen extends StatelessWidget {
  const AiSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AiSettingsViewModel>();
    return Scaffold(
      appBar: AppBar(title: const Text('AI for study tools')),
      body: viewModel.isLoading
          ? const Center(child: CircularProgressIndicator())
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  padding: const EdgeInsets.only(top: 8, bottom: 24),
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Text(
                        'Summaries, quizzes and flashcards are made by '
                        "ChatGPT, through your own OpenAI account. To make "
                        "them, your notes' text is sent to OpenAI, and each "
                        'one uses a little of your OpenAI credit.',
                      ),
                    ),
                    const _Heading('OpenAI key'),
                    if (viewModel.hasKey)
                      _SavedKey(viewModel: viewModel)
                    else
                      _KeyField(viewModel: viewModel),
                    const Divider(height: 32),
                    const _Heading('Model'),
                    _ModelField(viewModel: viewModel),
                    const Divider(height: 32),
                    const _Heading('Used on this phone'),
                    _Usage(viewModel: viewModel),
                  ],
                ),
              ),
            ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

class _SavedKey extends StatelessWidget {
  const _SavedKey({required this.viewModel});

  final AiSettingsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(LucideIcons.keyRound),
      title: const Text('Key saved'),
      subtitle: Text(
        'Ends in ${viewModel.keyEnding}. It stays locked on this phone, out '
        'of backups.',
      ),
      trailing: TextButton(
        onPressed: () => _remove(context),
        child: const Text('Remove'),
      ),
    );
  }

  Future<void> _remove(BuildContext context) async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove the key?'),
        content: const Text(
          "Study tools can't make anything new until you paste a key again. "
          "What they've made stays.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (remove ?? false) await viewModel.removeKey();
  }
}

class _KeyField extends StatefulWidget {
  const _KeyField({required this.viewModel});

  final AiSettingsViewModel viewModel;

  @override
  State<_KeyField> createState() => _KeyFieldState();
}

class _KeyFieldState extends State<_KeyField> {
  final _key = TextEditingController();
  String? _problem;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_key.text.trim().isEmpty) return;
    setState(() => _problem = null);
    try {
      await widget.viewModel.saveKey(_key.text);
    } on AiException catch (error) {
      if (mounted) setState(() => _problem = aiProblemText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final checking = widget.viewModel.isChecking;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _key,
            enabled: !checking,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'Paste your OpenAI key',
              helperText:
                  'Make one at platform.openai.com/api-keys. It starts '
                  'with sk-.',
              helperMaxLines: 2,
              errorText: _problem,
              errorMaxLines: 4,
              border: const OutlineInputBorder(),
            ),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: checking ? null : _save,
              child: Text(checking ? 'Checking…' : 'Save key'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModelField extends StatefulWidget {
  const _ModelField({required this.viewModel});

  final AiSettingsViewModel viewModel;

  @override
  State<_ModelField> createState() => _ModelFieldState();
}

class _ModelFieldState extends State<_ModelField> {
  late final _model = TextEditingController(text: widget.viewModel.model);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _save();
    });
  }

  @override
  void dispose() {
    _model.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_model.text.trim() == widget.viewModel.model) return;
    await widget.viewModel.setModel(_model.text);
    if (mounted) _model.text = widget.viewModel.model;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: TextField(
        controller: _model,
        focusNode: _focus,
        autocorrect: false,
        enableSuggestions: false,
        decoration: const InputDecoration(
          labelText: 'OpenAI model',
          helperText:
              '${AiRepository.defaultModel} is cheap and works well for '
              'notes. Leave it empty to go back to it.',
          helperMaxLines: 3,
          border: OutlineInputBorder(),
        ),
        onSubmitted: (_) => _save(),
      ),
    );
  }
}

class _Usage extends StatelessWidget {
  const _Usage({required this.viewModel});

  final AiSettingsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final usage = viewModel.usage;
    final cost = viewModel.cost;
    final since = usage.since;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (since == null)
            const Text('Nothing yet.')
          else ...[
            Text(
              usage.requests == 1
                  ? 'Asked the AI once since '
                        '${MaterialLocalizations.of(context).formatMediumDate(since.toLocal())}.'
                  : 'Asked the AI ${countText(usage.requests)} times since '
                        '${MaterialLocalizations.of(context).formatMediumDate(since.toLocal())}.',
            ),
            const SizedBox(height: 8),
            Text(
              'It read ${countText(usage.tokens.input)} tokens and wrote '
              '${countText(usage.tokens.output)}.',
            ),
            const SizedBox(height: 8),
            Text(
              cost == null
                  ? "The app doesn't know what ${viewModel.model} costs."
                  : 'About ${dollarText(cost)} at ${viewModel.model} '
                        'prices.',
              style: theme.textTheme.titleMedium,
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'A token is about four letters. OpenAI\'s usage page, '
            'platform.openai.com/usage, has the exact amount.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (since != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _reset(context),
              icon: const Icon(LucideIcons.rotateCcw),
              label: const Text('Count from zero'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _reset(BuildContext context) async {
    final reset = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Count from zero?'),
        content: const Text(
          'This only resets the count on this phone. It changes nothing on '
          'your OpenAI account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Count from zero'),
          ),
        ],
      ),
    );
    if (reset ?? false) await viewModel.resetUsage();
  }
}

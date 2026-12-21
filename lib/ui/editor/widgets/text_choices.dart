import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/text_font.dart';
import '../../../domain/models/text_preferences.dart';
import '../../fonts/widgets/font_sheet.dart';
import '../view_models/editor_view_model.dart';

/// The language handwriting is read in.
HandwritingLanguage handwritingLanguage(EditorViewModel viewModel) =>
    handwritingLanguages.firstWhere(
      (language) => language.tag == viewModel.textPreferences.language,
    );

/// Picks the language handwriting is read in, and the font its text gets.
class TextChoices extends StatelessWidget {
  const TextChoices({
    super.key,
    required this.viewModel,
    required this.onLanguageChanged,
  });

  final EditorViewModel viewModel;
  final VoidCallback onLanguageChanged;

  Future<void> _pickFont(BuildContext context) async {
    final picked = await showFontSheet(
      context,
      current: viewModel.textPreferences.font,
    );
    if (picked != null) viewModel.setDefaultFont(picked.key);
  }

  @override
  Widget build(BuildContext context) {
    final font = viewModel.textPreferences.font;
    final current = handwritingLanguage(viewModel).tag;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        DropdownMenu<String>(
          label: const Text('I write in'),
          leadingIcon: const Icon(LucideIcons.languages),
          width: 250,
          menuHeight: 320,
          requestFocusOnTap: false,
          initialSelection: current,
          dropdownMenuEntries: [
            for (final language in handwritingLanguages)
              DropdownMenuEntry(value: language.tag, label: language.name),
          ],
          onSelected: (tag) {
            if (tag == null || tag == current) return;
            viewModel.setHandwritingLanguage(tag);
            onLanguageChanged();
          },
        ),
        OutlinedButton.icon(
          icon: const Icon(LucideIcons.type),
          label: Text(
            (font == null ? null : TextFont.fromKey(font)?.name) ??
                TextFont.appName,
          ),
          onPressed: () => _pickFont(context),
        ),
      ],
    );
  }
}

/// Asks to download [language], which reading it needs.
class LanguageDownload extends StatelessWidget {
  const LanguageDownload({
    super.key,
    required this.language,
    required this.onDownload,
  });

  final String language;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'To read $language handwriting, the app needs a small download, once '
        '(about 20 MB). After that it works without internet, and your '
        'writing never leaves your device.',
      ),
      const SizedBox(height: 12),
      FilledButton.icon(
        icon: const Icon(LucideIcons.download),
        label: Text('Download $language'),
        onPressed: onDownload,
      ),
    ],
  );
}

/// Says what the app is busy with.
class TextBusy extends StatelessWidget {
  const TextBusy(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const SizedBox.square(
        dimension: 24,
        child: CircularProgressIndicator(strokeWidth: 3),
      ),
      const SizedBox(width: 16),
      Expanded(child: Text(label)),
    ],
  );
}

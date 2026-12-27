import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/layout/window_size.dart';
import '../view_models/reading_view_model.dart';

/// Names of the languages phones mostly have voices for. Others show their
/// tag.
const _names = {
  'ar': 'Arabic',
  'bn': 'Bengali',
  'ceb': 'Cebuano',
  'cs': 'Czech',
  'da': 'Danish',
  'de': 'German',
  'el': 'Greek',
  'en': 'English',
  'es': 'Spanish',
  'fi': 'Finnish',
  'fil': 'Filipino',
  'fr': 'French',
  'he': 'Hebrew',
  'hi': 'Hindi',
  'hu': 'Hungarian',
  'id': 'Indonesian',
  'it': 'Italian',
  'ja': 'Japanese',
  'jv': 'Javanese',
  'ko': 'Korean',
  'ms': 'Malay',
  'nb': 'Norwegian',
  'nl': 'Dutch',
  'pl': 'Polish',
  'pt': 'Portuguese',
  'ro': 'Romanian',
  'ru': 'Russian',
  'sv': 'Swedish',
  'ta': 'Tamil',
  'th': 'Thai',
  'tl': 'Filipino',
  'tr': 'Turkish',
  'uk': 'Ukrainian',
  'ur': 'Urdu',
  'vi': 'Vietnamese',
  'yue': 'Cantonese',
  'zh': 'Chinese',
};

/// Such as "English (US)" for "en-US".
String voiceName(String tag) {
  final [language, ...rest] = tag.split('-');
  final country = rest.where((part) => part.length == 2).firstOrNull;
  final name = _names[language] ?? language;
  return country == null ? name : '$name (${country.toUpperCase()})';
}

/// Picks the language of the voice that reads, from those on the phone.
Future<void> showVoiceSheet(BuildContext context, ReadingViewModel reading) {
  final languages = reading.languages();
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => FutureBuilder(
      future: languages,
      builder: (context, found) {
        final tags = [...?found.data]
          ..sort((a, b) => voiceName(a).compareTo(voiceName(b)));
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.only(bottom: 16 + coveredBottom(context)),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
                child: Text(
                  'Voice',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(
                  "Pick the language your notes are in. These are your phone's "
                  'own voices, and they work without internet. Its settings '
                  'have more, under "Text-to-speech".',
                ),
              ),
              for (final tag in [null, ...tags])
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                  title: Text(tag == null ? "The phone's own" : voiceName(tag)),
                  selected: tag == reading.language,
                  trailing: tag == reading.language
                      ? const Icon(LucideIcons.check)
                      : null,
                  onTap: () {
                    Navigator.pop(context);
                    reading.setLanguage(tag);
                  },
                ),
            ],
          ),
        );
      },
    ),
  );
}

import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../data/services/phone_voice.dart';
import '../../../domain/models/reading_preferences.dart';
import '../view_models/reading_view_model.dart';
import 'reading_bar.dart';

/// Has flashcards read as they show: the front, and then the answer. Off
/// until it's tapped, and remembered.
class ReadCardsButton extends StatefulWidget {
  const ReadCardsButton({super.key, required this.text});

  /// What the card shows now; null when there's none.
  final String? text;

  @override
  State<ReadCardsButton> createState() => _ReadCardsButtonState();
}

class _ReadCardsButtonState extends State<ReadCardsButton> {
  late final PhoneVoice? _voice = context.read<PhoneVoice?>();
  late final SettingsRepository? _settings = context
      .read<SettingsRepository?>();
  ReadingPreferences? _preferences;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final preferences = await _settings?.readingPreferences();
    if (!mounted) return;
    setState(() => _preferences = preferences);
    unawaited(_read());
  }

  @override
  void didUpdateWidget(ReadCardsButton old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) unawaited(_read());
  }

  // It ends by itself.
  void _onEvent(VoiceEvent event) {}

  Future<void> _read() async {
    final voice = _voice;
    final preferences = _preferences;
    if (voice == null || !(preferences?.readsCards ?? false)) return;
    final text = widget.text;
    if (text == null) return voice.release(_onEvent);
    voice.take(_onEvent);
    final heard = await voice.speak(
      text,
      speed: preferences!.speed,
      language: preferences.language,
    );
    if (heard || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(readingEndText(ReadingEnd.noVoice)!)),
    );
    await _set(false);
  }

  Future<void> _set(bool on) async {
    // The speed may have been changed elsewhere since.
    final preferences = (await _settings!.readingPreferences()).withReadsCards(
      on,
    );
    await _settings.setReadingPreferences(preferences);
    if (!mounted) return;
    setState(() => _preferences = preferences);
    if (on) return _read();
    await _voice?.release(_onEvent);
  }

  @override
  void dispose() {
    unawaited(_voice?.release(_onEvent));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preferences = _preferences;
    if (preferences == null || !(_voice?.isAvailable ?? false)) {
      return const SizedBox.shrink();
    }
    final on = preferences.readsCards;
    return IconButton(
      tooltip: on ? 'Stop reading cards aloud' : 'Read cards aloud',
      isSelected: on,
      icon: Icon(on ? LucideIcons.volume2 : LucideIcons.volumeX),
      onPressed: () => _set(!on),
    );
  }
}

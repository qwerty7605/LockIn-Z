import 'package:flutter/foundation.dart';

import '../../../domain/models/text_preferences.dart';
import '../../../domain/models/tool_preferences.dart';

/// The settings for writing and drawing. They're the same in every notebook, so
/// they can be changed in one that's open and in the app's Settings.
mixin WritingSettings on ChangeNotifier {
  @protected
  ToolPreferences get toolPreferences;

  /// Takes over [value], and shows and saves it.
  @protected
  void setToolPreferences(ToolPreferences value);

  /// The language handwriting is read in, and the font new text gets.
  TextPreferences get textPreferences;

  /// Takes over [value], and shows and saves it.
  @protected
  void setTextPreferences(TextPreferences value);

  /// Whether [language], the picked one if none is given, is on the device,
  /// ready to read.
  Future<bool> canReadHandwriting({String? language});

  /// Takes over the text settings as they're saved, as when the language of
  /// the handwriting was picked somewhere else.
  Future<void> reloadTextPreferences();

  /// The tool a pen uses while the button on its side is held; null to
  /// keep the picked tool.
  EditorTool? get penButton => toolPreferences.penButton;

  void setPenButton(EditorTool? tool) =>
      setToolPreferences(toolPreferences.withPenButton(tool));

  /// Whether [tool] draws only straight lines.
  bool drawsStraight(EditorTool tool) =>
      toolPreferences.straight.contains(tool);

  /// Makes [tool] draw only straight lines, or freely again.
  void setDrawsStraight(EditorTool tool, bool value) =>
      setToolPreferences(toolPreferences.withStraight(tool, value));

  /// Whether holding still at the end of a stroke makes it a neat shape,
  /// and for how long to hold.
  bool get holdForShapes => toolPreferences.holdForShapes;
  Duration get holdTime => toolPreferences.holdTime;

  void setHoldForShapes(bool value) =>
      setToolPreferences(toolPreferences.withHoldForShapes(value));

  void setHoldTime(Duration time) =>
      setToolPreferences(toolPreferences.withHoldTime(time));

  /// Whether writing makes the sound of its tool on paper.
  bool get writingSound => toolPreferences.writingSound;

  /// How loud writing sounds, from 0 to 1.
  double get writingSoundVolume => toolPreferences.writingSoundVolume;

  void setWritingSound(bool on) =>
      setToolPreferences(toolPreferences.withWritingSound(on));

  void setWritingSoundVolume(double volume) =>
      setToolPreferences(toolPreferences.withWritingSoundVolume(volume));

  /// The sound [tool] makes, or null for none.
  WritingSoundKind? writingSoundOf(SoundingTool tool) =>
      toolPreferences.writingSoundOf(tool);

  /// Makes [tool] sound like [sound], or not at all, and lets it be heard.
  void setWritingSoundOf(SoundingTool tool, WritingSoundKind? sound) {
    setToolPreferences(toolPreferences.withWritingSoundOf(tool, sound));
    playWritingSound(sound);
  }

  /// Lets the sound of the tool in use be heard, as loud as it's set.
  void hearWritingSound() {
    final tool = toolPreferences.soundingToolOf(toolPreferences.tool);
    playWritingSound(
      writingSoundOf(tool ?? SoundingTool.ballpoint) ??
          SoundingTool.ballpoint.ownSound,
    );
  }

  /// Plays a little of [sound]; with null, only what's still playing stops.
  void playWritingSound(WritingSoundKind? sound);

  /// What touches with several fingers, or a held finger, do.
  QuickTouches get quickTouches => toolPreferences.quickTouches;

  void setQuickTouch(QuickTouch touch, QuickTouchAction action) =>
      setToolPreferences(toolPreferences.withQuickTouch(touch, action));

  void setDefaultFont(String? key) =>
      setTextPreferences(textPreferences.withFont(key));

  void setHandwritingLanguage(String language) =>
      setTextPreferences(textPreferences.withLanguage(language));

  /// Turns on or off that writing becomes text by itself after a pause.
  void setAutoText(bool value) =>
      setTextPreferences(textPreferences.withAuto(value));

  void setAutoTextPause(Duration pause) =>
      setTextPreferences(textPreferences.withPause(pause));
}

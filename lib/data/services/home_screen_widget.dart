import 'dart:io';

import 'package:home_widget/home_widget.dart';

/// The app's home screen widgets, by their Android names.
enum HomeScreenWidgetKind {
  today('TodayWidget'),
  timer('TimerWidget'),
  exams('ExamWidget');

  const HomeScreenWidgetKind(this.androidName);

  final String androidName;
}

/// The home screen widgets' data, kept where the widgets read it, and
/// what's tapped on them.
class HomeScreenWidget {
  const HomeScreenWidget();

  /// Keeps [values] for the widgets and redraws them. Values that are null
  /// are taken away.
  Future<void> show(Map<String, Object?> values) async {
    // Only Android has the widgets so far.
    if (!Platform.isAndroid) return;
    for (final MapEntry(:key, :value) in values.entries) {
      await HomeWidget.saveWidgetData<Object>(key, value);
    }
    for (final kind in HomeScreenWidgetKind.values) {
      await HomeWidget.updateWidget(androidName: kind.androidName);
    }
  }

  /// Runs [action] in the background when a widget's button is tapped,
  /// even with the app closed. It must be a top-level function marked
  /// `@pragma('vm:entry-point')`.
  Future<void> onButton(Future<void> Function(Uri? uri) action) async {
    if (!Platform.isAndroid) return;
    await HomeWidget.registerInteractivityCallback(action);
  }

  /// Where a widget opened the app, as a link like `lockinz://focus`: the
  /// one it opened with first, then each time after.
  Stream<Uri> get opened async* {
    if (!Platform.isAndroid) return;
    if (await HomeWidget.initiallyLaunchedFromHomeWidget() case final uri?) {
      yield uri;
    }
    await for (final uri in HomeWidget.widgetClicked) {
      if (uri != null) yield uri;
    }
  }

  /// Whether the phone's home screen can add a widget when asked.
  Future<bool> canAdd() async {
    if (!Platform.isAndroid) return false;
    return await HomeWidget.isRequestPinWidgetSupported() ?? false;
  }

  /// Asks the home screen to add [kind]; the phone asks the user.
  Future<void> add(HomeScreenWidgetKind kind) =>
      HomeWidget.requestPinWidget(androidName: kind.androidName);
}

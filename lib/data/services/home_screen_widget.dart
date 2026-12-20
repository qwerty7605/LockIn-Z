import 'dart:io';

import 'package:home_widget/home_widget.dart';

/// The home screen widget's data, kept where the widget reads it.
class HomeScreenWidget {
  const HomeScreenWidget();

  /// Keeps [values] for the widget and redraws it. Values that are null
  /// are taken away.
  Future<void> show(Map<String, Object?> values) async {
    // Only Android has the widget so far.
    if (!Platform.isAndroid) return;
    for (final MapEntry(:key, :value) in values.entries) {
      await HomeWidget.saveWidgetData<Object>(key, value);
    }
    await HomeWidget.updateWidget(androidName: 'TodayWidget');
  }
}

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/pretend_plans.dart';
import 'settings_repository.dart';

/// What a preview of the plans has instead of a shop and a server: pretend
/// ones, on a day that can be moved ahead. Only builds with [isPlansPreview]
/// have one, kept in the settings so a plan is still there the next time.
class PlansPreview extends ChangeNotifier {
  PlansPreview(this._settings) {
    shop.addListener(_changed);
    server.onChanged = _changed;
  }

  final SettingsRepository _settings;
  Duration _ahead = Duration.zero;

  late final shop = PretendShop(clock: now);
  late final server = PretendPlanServer(clock: now);

  /// The day it is in the preview.
  DateTime now() => DateTime.now().add(_ahead);

  /// Goes on where the app was closed. To call before anything else.
  Future<void> load() async {
    final kept = await _settings.plansPreview() ?? const {};
    if (kept['ahead'] case final int micros) {
      _ahead = Duration(microseconds: micros);
    }
    server.restore(kept['server']);
    shop.restore(kept['shop']);
  }

  /// Has [pdfs] used, as if much was made with the study tools.
  void use(double pdfs) => server.use(pdfs);

  /// Moves the day a month ahead.
  void skipMonth() {
    final today = now().toUtc();
    _ahead += addMonths(today, 1).difference(today);
    _changed();
  }

  /// Forgets every plan, and goes back to today.
  void startOver() {
    _ahead = Duration.zero;
    server.restore(null);
    shop.restore(null);
  }

  void _changed() {
    unawaited(
      _settings.setPlansPreview({
        'ahead': _ahead.inMicroseconds,
        'server': server.toJson(),
        'shop': shop.toJson(),
      }),
    );
    notifyListeners();
  }

  @override
  void dispose() {
    shop.dispose();
    super.dispose();
  }
}

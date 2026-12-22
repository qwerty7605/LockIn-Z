import 'package:flutter/foundation.dart';

import '../../domain/models/page_clip.dart';

/// What was copied from a page last, to paste on a page of any notebook.
/// It's kept while the app is open, apart from the phone's own clipboard,
/// so what's copied there stays.
class PageClipRepository extends ChangeNotifier {
  PageClip? _clip;
  bool _isNew = false;

  /// What was copied last; null if nothing was, or it was put away.
  PageClip? get clip => _clip;

  /// Whether it hasn't been pasted yet.
  bool get isNew => _isNew;

  /// Keeps [clip] instead of what was copied before.
  void copy(PageClip clip) {
    _clip = clip;
    _isNew = true;
    notifyListeners();
  }

  /// Notes that it was pasted. It can be pasted again.
  void pasted() {
    if (!_isNew) return;
    _isNew = false;
    notifyListeners();
  }

  /// Puts what was copied away.
  void forget() {
    if (_clip == null) return;
    _clip = null;
    _isNew = false;
    notifyListeners();
  }
}

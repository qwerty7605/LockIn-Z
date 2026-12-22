import 'package:flutter/foundation.dart';

import '../../domain/models/outside_text.dart';
import '../../domain/models/page_clip.dart';
import '../services/phone_clipboard.dart';

/// What was copied from a page last, to paste on a page of any notebook.
/// It's kept while the app is open, apart from the phone's own clipboard,
/// so what's copied there stays and can be pasted too.
class PageClipRepository extends ChangeNotifier {
  PageClipRepository({PhoneClipboard? phoneClipboard})
    : _phone = phoneClipboard ?? PhoneClipboard();

  final PhoneClipboard _phone;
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

  /// Whether [clip] was copied after what's on the phone's clipboard, which
  /// isn't read for this. Also if the phone doesn't say when that was.
  Future<bool> isNewest() async {
    final clip = _clip;
    if (clip == null) return false;
    final other = await _phone.copiedAt();
    return other == null || !other.isAfter(clip.copiedAt);
  }

  /// The text on the phone's clipboard, ready for a page: empty if it holds
  /// none. Cut after [maxOutsideText] characters, with [cut] true.
  Future<({String text, bool cut})> phoneText() async =>
      shortened(copiedText(await _phone.readText() ?? ''), maxOutsideText);

  /// Puts what was copied away.
  void forget() {
    if (_clip == null) return;
    _clip = null;
    _isNew = false;
    notifyListeners();
  }
}

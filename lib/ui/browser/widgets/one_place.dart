import 'package:flutter/widgets.dart';

/// Shows [child], which is all of [what] and can be in one place at a time,
/// such as a website: Android doesn't show the same one twice, not even for
/// the moment in which a screen slides away. The newest place gets it, once
/// it's gone from the one before.
class OnePlace extends StatefulWidget {
  const OnePlace({super.key, required this.what, required this.child});

  final Object what;
  final Widget child;

  @override
  State<OnePlace> createState() => _OnePlaceState();
}

class _OnePlaceState extends State<OnePlace> {
  /// Which place each is at.
  static final _places = Expando<_OnePlaceState>();

  bool _isHere = false;

  @override
  void initState() {
    super.initState();
    _take();
  }

  @override
  void didUpdateWidget(OnePlace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.what == widget.what) return;
    _leave(oldWidget.what);
    _take();
  }

  @override
  void dispose() {
    _leave(widget.what);
    super.dispose();
  }

  void _leave(Object what) {
    if (_places[what] == this) _places[what] = null;
    _isHere = false;
  }

  void _take() {
    final what = widget.what;
    if (_places[what] == null) {
      _places[what] = this;
      _isHere = true;
      return;
    }
    _afterFrame(what, () {
      final before = _places[what];
      _places[what] = this;
      if (before == null) return setState(() => _isHere = true);
      before._giveUp();
      _afterFrame(what, () {
        if (_places[what] == this) setState(() => _isHere = true);
      });
    });
  }

  void _giveUp() => setState(() => _isHere = false);

  /// Does [then] once the screen is drawn, and what's gone from it with it,
  /// if [what] is still to be shown here.
  void _afterFrame(Object what, VoidCallback then) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.what == what) then();
      });

  @override
  Widget build(BuildContext context) =>
      _isHere ? widget.child : const SizedBox.expand();
}

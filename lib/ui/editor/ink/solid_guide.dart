import 'package:flutter/rendering.dart' show Offset;

import 'guide.dart';
import 'ink_pointer.dart';

/// A tool that covers a part of the page, without hollows in its outline.
abstract interface class SolidTool implements ToolOnPage {
  ToolPlace get place;

  /// The place on its outline nearest to [at], and the way out from there,
  /// one long. Both as they are from the tool.
  (Offset, Offset) edgeNear(Offset at);
}

/// Keeps ink off a [tool] it can't go through: it stops at the outline and
/// goes on along it.
class SolidGuide extends Guide {
  /// For ink [width] thick, in page points, that starts at [start]. With
  /// [holds], a line that starts near the outline or comes to it stays on it,
  /// though the hand strays a little.
  SolidGuide(
    this.tool,
    InkPointer start, {
    required this.width,
    required this.holds,
  }) : _hold = EdgeHold() {
    final away = _away(tool.place.fromTool(Offset(start.x, start.y)));
    if (holds && away <= nearEdge(start)) _hold.start(away);
    _touched = _hold.isOn;
  }

  SolidGuide._goingOn(SolidGuide before, this.tool)
    : width = before.width,
      holds = before.holds,
      _hold = EdgeHold.from(before._hold),
      _touched = before._touched,
      _at = before._at;

  final SolidTool tool;
  final double width;
  final bool holds;
  final EdgeHold _hold;

  /// Where the line is, from the tool.
  Offset? _at;

  /// How far along the outline a line can go at once, in logical pixels. A
  /// hand that comes out further away went through the tool.
  static const _reach = 64.0;

  /// How far off the outline is still on it.
  static const _slack = 0.1;

  InkPointer? _asked;
  InkPointer? _answer;

  @override
  List<InkPointer> bends = const [];

  @override
  bool get touched => _touched;
  bool _touched = false;

  @override
  bool get isStraight => false;

  double get _half => width / 2 / tool.place.pixel;

  /// How far ink with its middle at [at] is from touching the tool; less than
  /// 0 on it.
  double _away(Offset at) {
    final (edge, out) = tool.edgeNear(at);
    final way = at - edge;
    return way.dx * out.dx + way.dy * out.dy - _half;
  }

  /// Where ink nearest to [at] just touches the tool, or is [away] from it.
  Offset _beside(Offset at, [double away = 0]) {
    final (edge, out) = tool.edgeNear(at);
    return edge + out * (_half + away);
  }

  @override
  bool blocks(Offset from, Offset to) =>
      _meets(tool.place.fromTool(from), tool.place.fromTool(to)) != null;

  /// Where a line straight from [from] to [to] comes to the tool; null if it
  /// doesn't.
  Offset? _meets(Offset from, Offset to) {
    double away(double share) => _away(Offset.lerp(from, to, share)!);
    if (away(0) > (to - from).distance) return null;
    // Without hollows, it only gets nearer and then further away.
    var (first, last) = (0.0, 1.0);
    while (last - first > 1e-4) {
      final third = (last - first) / 3;
      if (away(first + third) < away(last - third)) {
        last -= third;
      } else {
        first += third;
      }
    }
    if (away(last) >= -_slack) return null;
    if (away(0) <= 0) return from;
    var (off, on) = (0.0, last);
    while (on - off > 1e-6) {
      final middle = (off + on) / 2;
      if (away(middle) > 0) {
        off = middle;
      } else {
        on = middle;
      }
    }
    return Offset.lerp(from, to, off);
  }

  @override
  InkPointer follow(InkPointer pointer) {
    if (identical(pointer, _asked)) return _answer!;
    _asked = pointer;
    final passed = <Offset>[];
    final hand = tool.place.fromTool(Offset(pointer.x, pointer.y));
    final to = _at = _next(hand, passed);
    InkPointer at(Offset place) {
      final to = tool.place.onPage(place);
      return pointer.onAnotherPage(to.dx, to.dy, 1 / pointer.pixel);
    }

    bends = [for (final place in passed) at(place)];
    return _answer = to == hand ? pointer : at(to);
  }

  /// Where the line goes from where it is, for a [hand] there, and what it
  /// has [passed] then.
  Offset _next(Offset hand, List<Offset> passed) {
    final away = _away(hand);
    var from = _at;
    if (from == null) return _hold.isOn || away < 0 ? _beside(hand) : hand;
    // Shapes that aren't lines are made to fit with [blocks].
    if (!holds) return hand;
    if (!_hold.isOn) {
      final meets = _meets(from, hand);
      if (meets == null) return hand;
      _hold.start();
      _touched = true;
      passed.add(from = meets);
    }
    final off = _hold.drawn(away);
    final to = off == away ? hand : _beside(hand, off);
    if (!_goesTo(from, to, passed)) {
      // The hand went through the tool, and the line waits for it.
      _hold.start();
      return from;
    }
    if (off == 0) _hold.grow((to - from).distance);
    return to;
  }

  /// Whether a line can go on [from] one place [to] another, along the outline
  /// where that's between them. It has [passed] that then. It can't if they're
  /// on different sides.
  bool _goesTo(Offset from, Offset to, List<Offset> passed) {
    if (_meets(from, to) == null) return true;
    final (start, end) = (_beside(from), _beside(to));
    if ((end - start).distance > _reach) return false;
    passed.add(start);
    _bend(start, end, passed);
    passed.add(end);
    return true;
  }

  /// Adds what the outline has between [from] and [to] to [passed], so that a
  /// line there doesn't cut its corners. Halving the way [more] times gets it
  /// into the sharpest.
  void _bend(Offset from, Offset to, List<Offset> passed, [int more = 20]) {
    if (more == 0 || _meets(from, to) == null) return;
    final middle = _beside((from + to) / 2);
    _bend(from, middle, passed, more - 1);
    passed.add(middle);
    _bend(middle, to, passed, more - 1);
  }

  @override
  SolidGuide? on(ToolOnPage tool) => tool.runtimeType == this.tool.runtimeType
      ? SolidGuide._goingOn(this, tool as SolidTool)
      : null;
}

import 'package:lockin_z/data/services/home_screen_widget.dart';

/// A [HomeScreenWidget] that keeps what it's given instead of drawing.
class FakeHomeScreenWidget implements HomeScreenWidget {
  FakeHomeScreenWidget({this.addable = true});

  final bool addable;
  final values = <String, Object?>{};
  final added = <HomeScreenWidgetKind>[];

  @override
  Future<void> show(Map<String, Object?> values) async =>
      this.values.addAll(values);

  @override
  Future<void> onButton(Future<void> Function(Uri? uri) action) async {}

  @override
  Stream<Uri> get opened => const Stream.empty();

  @override
  Future<bool> canAdd() async => addable;

  @override
  Future<void> add(HomeScreenWidgetKind kind) async => added.add(kind);
}

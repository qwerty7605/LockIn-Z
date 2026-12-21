import 'package:lockin_z/data/services/device_permissions.dart';

/// Writes down what it's asked instead of asking the user.
class FakeDevicePermissions implements DevicePermissions {
  final calls = <String>[];

  @override
  Future<void> requestNotifications() async => calls.add('notifications');

  @override
  Future<void> requestFiles() async => calls.add('files');

  @override
  Future<void> openSettings() async => calls.add('settings');
}

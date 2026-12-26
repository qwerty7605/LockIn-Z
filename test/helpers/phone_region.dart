import 'package:lockin_z/data/services/phone_region.dart';

/// Stands in for the phone's clock, which is elsewhere unless it's said to be
/// in the Philippines.
class FakePhoneRegion implements PhoneRegion {
  const FakePhoneRegion({this.isPhilippines = false});

  @override
  final bool isPhilippines;
}

import 'package:lockin_z/data/services/phone_region.dart';

/// Stands in for the phone's clock and language, which are of elsewhere
/// unless it's said to be in the Philippines, or where inches are used.
class FakePhoneRegion implements PhoneRegion {
  const FakePhoneRegion({
    this.isPhilippines = false,
    this.usesInches = false,
    this.handwritingLanguage = 'en',
  });

  @override
  final bool isPhilippines;

  @override
  final bool usesInches;

  @override
  final String? handwritingLanguage;
}

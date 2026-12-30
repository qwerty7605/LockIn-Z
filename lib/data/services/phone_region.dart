import 'dart:ui' show PlatformDispatcher;

import '../../domain/models/text_preferences.dart';

/// Where the phone's clock and language say it is. Nothing asks for the
/// phone's location.
class PhoneRegion {
  const PhoneRegion();

  /// Whether the clock is set to Philippine time.
  bool get isPhilippines {
    final now = DateTime.now();
    return isPhilippineTime(now.timeZoneName, now.timeZoneOffset);
  }

  /// Whether the time zone called [name], [ahead] of UTC, is the
  /// Philippines'. Its neighbors have the same time by other names, and
  /// America's Pacific time has the same name.
  static bool isPhilippineTime(String name, Duration ahead) =>
      ahead == const Duration(hours: 8) &&
      const {'PST', 'PHT', 'Philippine Standard Time'}.contains(name);

  /// The language the phone is set to, of those handwriting is read in; null
  /// if it's another one.
  String? get handwritingLanguage {
    final locale = PlatformDispatcher.instance.locale;
    return handwritingLanguageFor(
      locale.languageCode,
      script: locale.scriptCode,
      country: locale.countryCode,
    );
  }

  /// Whether people there measure in inches.
  bool get usesInches => isAmerican(
    PlatformDispatcher.instance.locale.countryCode,
    DateTime.now().timeZoneOffset,
  );

  /// Whether a phone set to the language of [country], with a clock [ahead]
  /// of UTC, is in the United States. Phones all over the world are set to
  /// American English, so its language alone doesn't tell.
  static bool isAmerican(String? country, Duration ahead) =>
      country == 'US' &&
      ahead >= const Duration(hours: -10) &&
      ahead <= const Duration(hours: -4);
}

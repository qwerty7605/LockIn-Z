/// Where the phone's clock says it is. Nothing asks for the phone's
/// location.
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
}

/// Version details. The CI build passes AURIX_VERSION and AURIX_BUILD
/// with --dart-define; local builds show the defaults.
abstract final class BuildInfo {
  static const String version =
      String.fromEnvironment('AURIX_VERSION', defaultValue: '1.0.0-dev');
  static const String buildNumber =
      String.fromEnvironment('AURIX_BUILD', defaultValue: '0');

  /// Development day this build belongs to, and the planned length.
  static const int devDay = 220;
  static const int plannedDays = 420;
  static const double progress = devDay / plannedDays;

  /// What the next development day delivers (shown on Home).
  static const String nextUp =
      'V2 (Days 211–420) has started. Next up: the phone calendar in Planner.';
}

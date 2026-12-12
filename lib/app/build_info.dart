/// Version details. The CI build passes AURIX_VERSION and AURIX_BUILD
/// with --dart-define; local builds show the defaults.
abstract final class BuildInfo {
  static const String version =
      String.fromEnvironment('AURIX_VERSION', defaultValue: '1.0.0-dev');
  static const String buildNumber =
      String.fromEnvironment('AURIX_BUILD', defaultValue: '0');

  /// Development day this build belongs to, and the planned length.
  static const int devDay = 210;
  static const int plannedDays = 210;
  static const double progress = devDay / plannedDays;

  /// What the next development day delivers (shown on Home).
  static const String nextUp =
      'V1 is complete. Next up: V2, contacts, phone calendar and a home-screen widget.';
}

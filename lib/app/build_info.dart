/// Version details. The CI build passes AURIX_VERSION and AURIX_BUILD
/// with --dart-define; local builds show the defaults.
abstract final class BuildInfo {
  static const String version =
      String.fromEnvironment('AURIX_VERSION', defaultValue: '0.1.0-dev');
  static const String buildNumber =
      String.fromEnvironment('AURIX_BUILD', defaultValue: '0');

  /// Development day this build belongs to, and the planned length.
  static const int devDay = 22;
  static const int plannedDays = 210;
  static const double progress = devDay / plannedDays;

  /// What the next development day delivers (shown on Home).
  static const String nextUp =
      'Next up: Days 23–25, polish (accessibility, bigger text, smoother screens).';
}

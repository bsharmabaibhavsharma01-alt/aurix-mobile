import 'package:aurix/app/build_info.dart';
import 'package:aurix/features/home/upcoming_features.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Build info has sensible values', () {
    expect(BuildInfo.version, isNotEmpty);
    expect(BuildInfo.devDay, inInclusiveRange(1, BuildInfo.plannedDays));
    expect(
      BuildInfo.progress,
      closeTo(BuildInfo.devDay / BuildInfo.plannedDays, 1e-9),
    );
  });

  test('Upcoming features have unique titles and a planned time', () {
    final titles = upcomingFeatures.map((f) => f.title).toSet();
    expect(titles.length, upcomingFeatures.length);
    for (final feature in upcomingFeatures) {
      expect(feature.arrives, isNotEmpty);
    }
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/src/map/review_points.dart';
import 'package:open_maps_core/open_maps_core.dart';

Review _review({
  required String id,
  required String subject,
}) =>
    Review(
      id: id,
      subject: subject,
      rating: 4,
      createdAt: DateTime.utc(2026, 1, 1),
    );

void main() {
  test('fasst Bewertungen je Subjekt zusammen, ohne Änderungen doppelt zu zählen',
      () {
    final points = reviewPointsOf([
      _review(
        id: 'A',
        subject: 'geo:52.3774847,9.7326998?q=Wilma%20Wunder&u=30',
      ),
      // Änderung: dieselbe Kennung, dasselbe Subjekt.
      _review(
        id: 'A',
        subject: 'geo:52.3774847,9.7326998?q=Wilma%20Wunder&u=30',
      ),
      _review(
        id: 'B',
        subject: 'geo:52.3774847,9.7326998?q=Wilma%20Wunder&u=30',
      ),
      _review(
        id: 'C',
        subject: 'geo:52.37,9.70?q=Falafel&u=25',
      ),
    ]);

    expect(points, hasLength(2));
    final wilma = points.firstWhere((p) => p.name == 'Wilma Wunder');
    expect(wilma.count, 2);
    expect(wilma.point.lat, closeTo(52.3774847, 1e-9));
    expect(wilma.point.lon, closeTo(9.7326998, 1e-9));
  });

  test('überspringt Subjekte ohne lesbare Geo-URI oder ohne Namen', () {
    final points = reviewPointsOf([
      _review(id: 'A', subject: 'urn:maresi:irgendwas'),
      _review(id: 'B', subject: 'geo:52.37,9.73?u=25'),
    ]);

    expect(points, isEmpty);
  });
}

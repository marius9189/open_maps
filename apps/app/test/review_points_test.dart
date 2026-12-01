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
      // Derselbe Ort mit anderem Unsicherheitsradius und anderer Kennung.
      _review(
        id: 'D',
        subject: 'geo:52.3774847,9.7326998?q=Wilma%20Wunder&u=50',
      ),
      _review(
        id: 'E',
        subject: 'geo:52.3774847,9.7326998?q=Wilma%20Wunder&u=10',
      ),
    ]);

    expect(points, hasLength(2));
    final wilma = points.firstWhere((p) => p.name == 'Wilma Wunder');
    expect(wilma.count, 4);
    expect(wilma.point.lat, closeTo(52.3774847, 1e-9));
    expect(wilma.point.lon, closeTo(9.7326998, 1e-9));
  });

  test('findet Bewertungspunkte über den Suchtext und grenzt den Ausschnitt ein',
      () {
    const wilma = MapReviewPoint(
      name: 'Wilma Wunder',
      point: GeoPoint(52.3774847, 9.7326998),
      count: 2,
    );
    const falafel = MapReviewPoint(
      name: 'Falafel Sultan',
      point: GeoPoint(52.3750004, 9.7020345),
      count: 1,
    );

    expect(
      matchingReviewPoints([wilma, falafel], 'wilma').map((p) => p.name),
      ['Wilma Wunder'],
    );
    expect(
      matchingReviewPoints([wilma, falafel], 'Hannover'),
      isEmpty,
    );
    // 9.70 liegt außerhalb des Ausschnitts um die Goseriede.
    expect(
      matchingReviewPoints(
        [wilma, falafel],
        'sultan',
        within: GeoBounds(52.3760, 9.7250, 52.3790, 9.7400),
      ),
      isEmpty,
    );
  });

  test('überspringt Subjekte ohne lesbare Geo-URI oder ohne Namen', () {
    final points = reviewPointsOf([
      _review(id: 'A', subject: 'urn:maresi:irgendwas'),
      _review(id: 'B', subject: 'geo:52.37,9.73?u=25'),
    ]);

    expect(points, isEmpty);
  });
}

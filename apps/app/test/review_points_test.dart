import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/src/map/review_points.dart';
import 'package:open_maps_core/open_maps_core.dart';

SearchResult _result(
  String label,
  double lat,
  double lon, {
  String source = 'photon',
}) =>
    SearchResult(
      label: label,
      point: GeoPoint(lat, lon),
      categoryId: 'other',
      source: source,
    );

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
      matchingReviewPoints([wilma, falafel], 'Wilma Wunder Hannover')
          .map((p) => p.name),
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

  test('ein Netz-POI verdrängt den gleichnamigen Bewertungspunkt', () {
    final merged = mergeLocalSearchResults(
      own: const [],
      review: [_result('Baba Mia', 52.3766, 9.7294, source: 'mangrove')],
      remote: [_result('Baba Mia', 52.37661, 9.72942)],
    );

    expect(merged.map((r) => r.label), ['Baba Mia']);
    expect(merged.single.source, 'photon', reason: 'der POI gewinnt');
  });

  test('ohne Netztreffer bleibt der Bewertungspunkt stehen', () {
    final merged = mergeLocalSearchResults(
      own: const [],
      review: [_result('Wilma Wunder', 52.3774847, 9.7326998)],
      remote: const [],
    );

    expect(merged.single.label, 'Wilma Wunder');
  });

  test('ein eigener Ort schlägt Bewertungspunkt und Netztreffer', () {
    final merged = mergeLocalSearchResults(
      own: [_result('Café', 52.37, 9.73, source: 'own')],
      review: [_result('Café', 52.37, 9.73, source: 'mangrove')],
      remote: [_result('Café', 52.37, 9.73)],
    );

    expect(merged, hasLength(1));
    expect(merged.single.source, 'own');
  });

  test('gleicher Name weit weg bleibt ein eigener Treffer', () {
    final merged = mergeLocalSearchResults(
      own: const [],
      review: [_result('Wilma Wunder', 52.3774847, 9.7326998)],
      remote: [_result('Wilma Wunder', 51.48, 7.22)],
    );

    expect(merged, hasLength(2));
  });

  test('überspringt Subjekte ohne lesbare Geo-URI oder ohne Namen', () {
    final points = reviewPointsOf([
      _review(id: 'A', subject: 'urn:maresi:irgendwas'),
      _review(id: 'B', subject: 'geo:52.37,9.73?u=25'),
    ]);

    expect(points, isEmpty);
  });
}

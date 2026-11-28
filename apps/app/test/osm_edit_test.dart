import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/src/osm/osm_edit.dart';
import 'package:open_maps_core/open_maps_core.dart';

void main() {
  const point = GeoPoint(52.3712, 9.7321);

  test('baut den Editor-Link für ein bekanntes Objekt', () {
    final uri = osmEditUri(type: 'node', id: 123, point: point);

    expect(uri, isNotNull);
    expect(uri!.host, 'www.openstreetmap.org');
    expect(uri.path, '/edit');
    expect(uri.queryParameters, {'node': '123'});
    expect(uri.fragment, 'map=19/52.37120/9.73210');
  });

  test('Way und Relation gehen genauso', () {
    expect(
      osmEditUri(type: 'way', id: 7, point: point)?.queryParameters,
      {'way': '7'},
    );
    expect(
      osmEditUri(type: 'relation', id: 7, point: point)?.queryParameters,
      {'relation': '7'},
    );
  });

  test('ohne brauchbare Kennung gibt es keinen Link', () {
    expect(osmEditUri(type: 'node', id: null, point: point), isNull);
    expect(osmEditUri(type: null, id: 1, point: point), isNull);
    expect(osmEditUri(type: 'node', id: 0, point: point), isNull);
    expect(osmEditUri(type: 'node', id: -1, point: point), isNull);
    expect(osmEditUri(type: 'changeset', id: 1, point: point), isNull);
  });
}

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps/src/config/services.dart';
import 'package:open_maps/src/osm/osm_endpoints.dart';
import 'package:open_maps/src/poi/nominatim_poi_details.dart';
import 'package:open_maps_core/open_maps_core.dart';

/// Der Freitext aus dem OSM-Tag `description` gehört in den Info-Block:
/// er ist die einzige Kurzbeschreibung, die OSM selbst mitliefert.
void main() {
  test('description kommt aus den extratags', () async {
    final source = NominatimPoiDetailsSource(client: _client({
      'osm_type': 'node',
      'osm_id': 123,
      'name': 'Brauerei',
      'extratags': {
        'description': 'Traditionsbrauerei seit 1876',
        'website': 'brauerei.example',
      },
    }));

    final details = await source.forPoi(
      point: const GeoPoint(52.37, 9.73),
      sourceRef: 'osm:node/123',
    );

    expect(details?.description, 'Traditionsbrauerei seit 1876');
    expect(details?.isEmpty, isFalse);
  });

  test('ohne description bleibt das Feld leer', () async {
    final source = NominatimPoiDetailsSource(client: _client({
      'osm_type': 'node',
      'osm_id': 123,
      'extratags': {'phone': '+49 511 123'},
    }));

    final details = await source.forPoi(
      point: const GeoPoint(52.37, 9.73),
      sourceRef: 'osm:node/123',
    );

    expect(details?.description, isNull);
  });

  test('Art und Kennung des OSM-Objekts bleiben erhalten', () async {
    final source = NominatimPoiDetailsSource(
      client: _client({
        'osm_type': 'way',
        'osm_id': 4242,
        'name': 'Brauerei',
      }),
      services: Services(osm: OsmEndpoints.production),
    );

    final details = await source.forPoi(
      point: const GeoPoint(52.37, 9.73),
      sourceRef: 'osm:way/4242',
    );

    expect(details?.osmType, 'way');
    expect(details?.osmId, 4242);
    expect(details?.osmRef, 'osm:way/4242');
    expect(details?.osmUrl, 'https://www.openstreetmap.org/way/4242');
  });

  test('unbekannte Objektarten ergeben keine Kennung', () async {
    final source = NominatimPoiDetailsSource(client: _client({
      'osm_type': 'changeset',
      'osm_id': 5,
    }));

    final details = await source.forPoi(
      point: const GeoPoint(52.37, 9.73),
    );

    expect(details?.osmType, isNull);
    expect(details?.osmRef, isNull);
    expect(details?.osmUrl, isNull);
  });
}

MockClient _client(Map<String, dynamic> item) => MockClient(
  (request) async => http.Response(
    jsonEncode([item]),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  ),
);

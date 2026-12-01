import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps/src/config/services.dart';
import 'package:open_maps/src/osm/osm_history.dart';

http.Response _history(List<Map<String, Object?>> versions) =>
    http.Response.bytes(
      utf8.encode(jsonEncode({'elements': versions})),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Map<String, Object?> _version({
  required int version,
  required String timestamp,
  required String name,
  bool visible = true,
}) =>
    {
      'type': 'node',
      'id': 11174608800,
      'version': version,
      'visible': visible,
      'timestamp': timestamp,
      'tags': {'name': name},
    };

void main() {
  final services = Services(osmHistoryBase: 'https://osm.test');

  test('erkennt eine Umbenennung als geschlossen und nennt den Zeitpunkt',
      () async {
    late Uri requested;
    final client = MockClient((request) async {
      requested = request.url;
      return _history([
        _version(
          version: 15,
          timestamp: '2026-01-13T14:03:52Z',
          name: 'Wilma Wunder',
        ),
        _version(
          version: 16,
          timestamp: '2026-05-12T16:54:05Z',
          name: 'Mezem',
        ),
      ]);
    });

    final status = await OsmHistorySource(
      client: client,
      services: services,
    ).lookup(name: 'Wilma Wunder', id: 11174608800);

    expect(requested.toString(), 'https://osm.test/api/0.6/node/11174608800/history.json');
    expect(status, isNotNull);
    expect(status!.currentName, 'Mezem');
    expect(status.isClosed, isTrue);
    expect(status.closedAt, DateTime.utc(2026, 5, 12, 16, 54, 5));
  });

  test('derselbe Name heute gilt nicht als geschlossen', () async {
    final client = MockClient((request) async => _history([
          _version(
            version: 1,
            timestamp: '2023-09-07T13:38:58Z',
            name: 'Wilma Wunder',
          ),
          _version(
            version: 2,
            timestamp: '2024-01-01T00:00:00Z',
            name: 'Wilma Wunder',
          ),
        ]));

    final status = await OsmHistorySource(
      client: client,
      services: services,
    ).lookup(name: 'Wilma Wunder', id: 1);

    expect(status, isNotNull);
    expect(status!.isClosed, isFalse);
    expect(status.currentName, 'Wilma Wunder');
  });

  test('ohne passende Historie bleibt der Punkt ohne Status', () async {
    final client = MockClient((request) async => _history([
          _version(
            version: 1,
            timestamp: '2023-09-07T13:38:58Z',
            name: 'Anderer Laden',
          ),
        ]));

    final status = await OsmHistorySource(
      client: client,
      services: services,
    ).lookup(name: 'Wilma Wunder', id: 1);

    expect(status, isNull);
  });
}

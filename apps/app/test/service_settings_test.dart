import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps/src/app_state.dart';
import 'package:open_maps/src/config/service_overrides.dart';
import 'package:open_maps/src/config/services.dart';
import 'package:open_maps/src/osm/osm_auth.dart';
import 'package:open_maps/src/osm/osm_endpoints.dart';
import 'package:open_maps/src/storage/settings_store.dart';
import 'package:open_maps_core/open_maps_core.dart';

class _MemorySettings implements SettingsStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

class _Store implements PlaceStore {
  final Map<String, Place> places = {};
  final List<PlaceList> folders = [];
  final _changes = StreamController<List<Place>>.broadcast();

  @override
  Future<List<Place>> all({bool includeDeleted = false}) async =>
      places.values.toList();

  @override
  Future<Place?> byId(String id) async => places[id];

  @override
  Future<void> save(Place place) async => places[place.id] = place;

  @override
  Future<void> remove(String id) async {}

  @override
  Stream<List<Place>> watch() => _changes.stream;

  @override
  Future<List<PlaceList>> lists() async => folders;

  @override
  Future<void> saveList(PlaceList list) async {}

  @override
  Future<void> close() async => _changes.close();
}

class _Search implements SearchProvider {
  @override
  Future<SearchOutcome> search(
    String query, {
    GeoPoint? near,
    int limit = 10,
    GeoBounds? within,
    List<String>? tags,
  }) async =>
      const SearchOutcome([]);
}

class _Reviews implements ReviewSource {
  @override
  Future<List<Review>> forSubject(String subject) async => const [];

  @override
  Future<List<Review>> inBounds(GeoBounds bounds) async => const [];

  @override
  DateTime? get lastFetchedAt => null;
}

class _Details implements PoiDetailsSource {
  @override
  Future<PoiDetails?> forPoi({
    required GeoPoint point,
    String? name,
    String? sourceRef,
  }) async =>
      null;
}

class _Summaries implements ReviewSummarySource {
  @override
  Future<ReviewSummary?> forSubject(String subject) async => null;
}

class _Wiki implements WikiSource {
  @override
  Future<List<WikiArticle>> near(
    GeoPoint point, {
    String? name,
    double radiusMeters = 600,
    int limit = 3,
    bool nameSearch = true,
    String? countryCode,
  }) async =>
      const [];
}

const _profile = ProviderProfile(
  id: 'test',
  label: 'Test',
  style: 'https://tiles.example/style.json',
  attribution: '',
);

AppState _state(Services services, _MemorySettings settings, {OsmAuth? osm}) =>
    AppState(
      store: _Store(),
      profile: _profile,
      services: services,
      settings: settings,
      search: _Search(),
      reviews: _Reviews(),
      details: _Details(),
      summaries: _Summaries(),
      wiki: _Wiki(),
      osm: osm,
    );

void main() {
  test('ein OSM-Wechsel ohne Zustimmung ändert nichts', () async {
    final settings = _MemorySettings()..values['osm.token'] = 'secret';
    final services = Services();
    final auth = OsmAuth(
      settings: settings,
      services: services,
      config: const OsmAuthConfig(
        clientId: 'client',
        redirectUri: 'https://app.example/',
      ),
      client: MockClient((_) async => http.Response('{}', 200)),
    );
    await auth.load();
    expect(auth.isSignedIn, isTrue);

    final state = _state(services, settings, osm: auth);
    await state.init();

    final before = services.osm.webBase;
    final candidate = ServiceOverrides(
      osmWebBase: 'https://osm.example',
      osmApiBase: 'https://osm.example',
      osmHistoryBase: Services.defaultOsmHistoryBase,
    );

    final refused = await state.applyService(ServiceSource.osm, candidate);
    expect(refused, isFalse);
    expect(services.osm.webBase, before);
    expect(auth.isSignedIn, isTrue);
    expect(settings.values['services.overrides'], anyOf(isNull, isEmpty));

    final applied = await state.applyService(
      ServiceSource.osm,
      candidate,
      signOutConfirmed: true,
    );
    expect(applied, isTrue);
    expect(services.osm.webBase, 'https://osm.example');
    expect(auth.isSignedIn, isFalse);
    expect(state.osmUsername, isNull);
    expect(
      settings.values['services.overrides'],
      contains('osm.example'),
    );
  });

  test('gespeicherte Adressen und Kartenstil gelten beim Start', () async {
    final settings = _MemorySettings()
      ..values['services.overrides'] = jsonEncode({
        'photon': 'https://photon.example',
        'mapStyle': 'openfreemap-dark',
      });
    // Der eigene Stil (nächster Test) braucht eine Quellenangabe.
    final services = Services();
    final state = _state(services, settings);
    await state.init();

    expect(services.photonBase, 'https://photon.example');
    expect(state.services.isCustom(ServiceSource.photon), isTrue);
    expect(state.profile.style, contains('/dark'));
    expect(state.defaultProfile.style, _profile.style);

    final document = await state.collectUserData();
    expect(document.settings.serviceOverrides?['photon'],
        'https://photon.example');

    final reset = await state.resetService(ServiceSource.photon);
    expect(reset, isTrue);
    expect(services.photonBase, Services.defaultPhotonBase);
    // Der Kartenstil bleibt beim Zurücksetzen einer anderen Quelle stehen.
    expect(state.profile.style, contains('/dark'));
  });

  test('eigene Quellenangabe landet am geladenen Profil', () async {
    final settings = _MemorySettings()
      ..values['services.overrides'] = jsonEncode({
        'mapStyle': 'https://tiles.example/style.json',
        'mapAttribution': '© OpenStreetMap-Mitwirkende',
      });
    final services = Services();
    final state = _state(services, settings);
    await state.init();

    expect(state.profile.style, 'https://tiles.example/style.json');
    expect(state.profile.attribution, '© OpenStreetMap-Mitwirkende');
  });

  test('zurück auf die Vorgabe des Baus', () async {
    final settings = _MemorySettings();
    final services = Services(osm: OsmEndpoints.production);
    final state = _state(services, settings);
    await state.init();

    expect(services.osm.isProduction, isTrue);
    final reset = await state.resetService(ServiceSource.osm);
    expect(reset, isTrue);
    expect(services.osm.webBase, Services.defaultOsm.webBase);
  });
}

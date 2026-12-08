import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:open_maps/src/app_state.dart';
import 'package:open_maps/src/config/services.dart';
import 'package:open_maps/src/storage/settings_store.dart';
import 'package:open_maps/src/sync/sync_config.dart';
import 'package:open_maps/src/sync/sync_controller.dart';
import 'package:open_maps/src/sync/webdav_client.dart';
import 'package:open_maps_core/open_maps_core.dart';

const _passphrase = 'ein sehr langes Sync-Passwort';
const _url = 'https://cloud.example/dav/open_maps/sync.enc';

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
      includeDeleted
          ? places.values.toList()
          : places.values.where((place) => !place.isDeleted).toList();

  @override
  Future<Place?> byId(String id) async => places[id];

  @override
  Future<void> save(Place place) async {
    places[place.id] = place;
    _changes.add(await all());
  }

  @override
  Future<void> remove(String id) async {}

  @override
  Stream<List<Place>> watch() => _changes.stream;

  @override
  Future<List<PlaceList>> lists() async => List.of(folders);

  @override
  Future<void> saveList(PlaceList list) async {
    folders
      ..removeWhere((entry) => entry.id == list.id)
      ..add(list);
  }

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

/// Ein WebDAV-Ziel im Speicher: GET, PUT mit ETags, MKCOL.
class _Server {
  String? text;
  String etag = 'e0';
  int version = 0;
  int puts = 0;
  bool failNextPut = false;
  String? replaceOnFail;

  int get gets => _gets;
  int _gets = 0;

  http.Client get client => MockClient((request) async {
        if (request.method == 'MKCOL') return http.Response('', 405);
        if (request.method == 'GET') {
          _gets++;
          if (text == null) return http.Response('', 404);
          return http.Response(text!, 200, headers: {'etag': etag});
        }
        if (request.method == 'PUT') {
          if (request.headers['If-None-Match'] == '*' && text != null) {
            return http.Response('', 412);
          }
          if (failNextPut) {
            failNextPut = false;
            if (replaceOnFail != null) {
              text = replaceOnFail;
              replaceOnFail = null;
              etag = 'e${++version}';
            }
            return http.Response('', 412);
          }
          final match = request.headers['If-Match'];
          if (match != null && match != etag) return http.Response('', 412);
          text = request.body;
          etag = 'e${++version}';
          puts++;
          return http.Response('', 201);
        }
        return http.Response('', 405);
      });
}

class _Harness {
  _Harness(this.settings, this.store, this.server);

  final _MemorySettings settings;
  final _Store store;
  final _Server server;
  late final AppState state;
  late final SyncController sync;

  Future<void> start() async {
    state = AppState(
      store: store,
      profile: _profile,
      services: Services(),
      settings: settings,
      search: _Search(),
      reviews: _Reviews(),
      details: _Details(),
      summaries: _Summaries(),
      wiki: _Wiki(),
    );
    await state.init();
    sync = SyncController(
      state: state,
      settings: settings,
      client: WebDavClient(server.client),
      debounce: const Duration(milliseconds: 10),
    );
    await sync.load();
    await sync.saveConfig(
      const SyncConfig(url: _url, username: 'ada', password: 'geheim'),
    );
    sync.rememberPassphrase(_passphrase);
  }
}

Place _place(String id, {String note = 'gut', DateTime? updatedAt}) {
  final at = updatedAt ?? DateTime.utc(2026, 1, 1);
  return Place(
    id: id,
    lat: 52.37,
    lon: 9.73,
    name: 'Café',
    note: note,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: at,
  );
}

UserDataDocument? _decode(String? text) =>
    text == null ? null : UserDataFile.decode(text, passphrase: _passphrase);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('erster Abgleich legt die Datei an und schreibt die Basis', () async {
    final server = _Server();
    final harness = _Harness(_MemorySettings(), _Store(), server);
    harness.store.places['a'] = _place('a');
    await harness.start();

    final outcome = await harness.sync.run();

    expect(outcome, isNotNull);
    expect(server.text, isNotNull);
    final document = _decode(server.text)!;
    expect(document.places.single.id, 'a');
    expect(harness.settings.values[SyncController.baseKey], isNotNull);
    expect(harness.sync.lastSyncAt, isNotNull);
  });

  test('ein zweites Gerät zieht Orte und Listen', () async {
    final server = _Server();
    final first = _Harness(_MemorySettings(), _Store(), server);
    first.store.places['a'] = _place('a');
    first.store.folders.add(PlaceList(
      id: 'l',
      name: 'Liste',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    ));
    await first.start();
    await first.sync.run();

    final second = _Harness(_MemorySettings(), _Store(), server);
    await second.start();
    await second.sync.run();

    expect(second.store.places.keys, ['a']);
    expect(second.store.folders.single.name, 'Liste');
    expect(second.settings.values[SyncController.baseKey], isNotNull);
  });

  test('der automatische Lauf hält bei einem Konflikt an, ohne zu schreiben',
      () async {
    final server = _Server();
    final first = _Harness(_MemorySettings(), _Store(), server);
    first.store.places['a'] = _place('a');
    await first.start();
    await first.sync.run();

    final second = _Harness(_MemorySettings(), _Store(), server);
    await second.start();
    await second.sync.run();

    // Beide ändern dieselbe Notiz.
    await first.store.save(_place('a',
        note: 'lokal eins', updatedAt: DateTime.utc(2026, 1, 2)));
    await first.sync.run();
    final before = server.text;
    await second.store.save(_place('a',
        note: 'lokal zwei', updatedAt: DateTime.utc(2026, 1, 3)));

    await expectLater(
      second.sync.run(automatic: true),
      throwsA(isA<SyncException>().having(
          (e) => e.kind, 'kind', SyncProblemKind.conflictPending)),
    );
    expect(server.text, before, reason: 'nichts darf hochgeladen werden');
    expect(second.sync.pendingConflicts, 1);

    // Mit Entscheidung: die Server-Fassung gilt.
    final outcome = await second.sync.run(
      resolve: (conflicts) async => SyncAnswers(
        fields: {conflicts.single.key: SyncChoice.remote},
      ),
    );
    expect(outcome, isNotNull);
    expect(second.store.places['a']!.note, 'lokal eins');
  });

  test('412: neu holen, neu mischen, dann schreiben', () async {
    final server = _Server();
    final harness = _Harness(_MemorySettings(), _Store(), server);
    harness.store.places['a'] = _place('a');
    await harness.start();

    // Ein anderes Gerät schreibt zwischen unserem Lesen und Schreiben.
    server.failNextPut = true;
    server.replaceOnFail = UserDataFile.encode(
      UserDataDocument(
        exportedAt: DateTime.utc(2026, 1, 2),
        places: [
          _place('c', updatedAt: DateTime.utc(2026, 1, 2)),
        ],
      ),
      passphrase: _passphrase,
    );

    final outcome = await harness.sync.run();

    expect(outcome, isNotNull);
    expect(harness.store.places.keys.toSet(), {'a', 'c'});
    expect(_decode(server.text)!.places.map((p) => p.id).toSet(), {'a', 'c'});
    expect(server.puts, 1);
    expect(server.gets, greaterThanOrEqualTo(2));
  });

  test('der Schalter „nach jeder Änderung“ startet den Abgleich', () async {
    final server = _Server();
    final harness = _Harness(_MemorySettings(), _Store(), server);
    harness.store.places['a'] = _place('a');
    await harness.start();
    await harness.sync.saveConfig(
      harness.sync.config.copyWith(autoSync: true),
    );

    harness.sync.onAppChanged();
    // Der Lauf rechnet mit der KDF; das dauert länger als der Zeitgeber.
    for (var i = 0;
        i < 200 &&
            harness.sync.lastOutcome == null &&
            harness.sync.lastProblem == null;
        i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }

    expect(
      server.text,
      isNotNull,
      reason: 'problem=${harness.sync.lastProblem} '
          '${harness.sync.lastProblemMessage} busy=${harness.sync.busy} '
          'pass=${harness.sync.hasPassphrase} '
          'auto=${harness.sync.config.autoSync} '
          'conf=${harness.sync.config.isConfigured}',
    );
    expect(harness.sync.lastOutcome, isNotNull);
  });

  test('die Sync-Passphrase bleibt nötig', () async {
    final server = _Server();
    final harness = _Harness(_MemorySettings(), _Store(), server);
    await harness.start();
    harness.sync.rememberPassphrase(null);

    expect(
      () => harness.sync.run(),
      throwsA(isA<SyncException>().having(
          (e) => e.kind, 'kind', SyncProblemKind.passphraseNeeded)),
    );
  });

  test('eine falsche Passphrase sagt es', () async {
    final server = _Server();
    final first = _Harness(_MemorySettings(), _Store(), server);
    first.store.places['a'] = _place('a');
    await first.start();
    await first.sync.run();

    final second = _Harness(_MemorySettings(), _Store(), server);
    await second.start();
    second.sync.rememberPassphrase('ein ganz anderes langes Passwort');
    await expectLater(
      second.sync.run(),
      throwsA(isA<SyncException>().having(
          (e) => e.kind, 'kind', SyncProblemKind.wrongPassphrase)),
    );
  });

  test('„ID nicht mitsynchronisieren“ schreibt die ID nicht um', () async {
    final server = _Server();
    final harness = _Harness(_MemorySettings(), _Store(), server);
    await harness.start();
    await harness.sync.run();

    // Ein natives Dokument mit einer ID auf dem Server, lokal keine.
    final identity = IdentityVault.seal(
      identity: ReviewIdentity.generate(),
      passphrase: 'ein sehr langes Passwort',
      iterations: IdentityVault.minIterations,
    );
    server.text = UserDataFile.encode(
      UserDataDocument(
        exportedAt: DateTime.utc(2026, 1, 2),
        identities: [identity],
      ),
      passphrase: _passphrase,
    );
    server.etag = 'e-neu';

    await harness.sync.saveConfig(
      (harness.sync.config).copyWith(includeIdentity: false),
    );
    await harness.sync.run();

    final pushed = _decode(server.text)!;
    expect(pushed.identities, isNotEmpty,
        reason: 'die fremde ID bleibt unangetastet im Dokument');
    expect(harness.state.identity, isNull);
  });
}

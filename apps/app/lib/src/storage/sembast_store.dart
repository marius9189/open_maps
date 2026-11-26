import 'dart:async';

import 'package:open_maps_core/open_maps_core.dart';
// honey: web-only — die Vorstufe läuft im Browser; für Android/iOS wird hier
// später databaseFactoryIo eingesetzt, die Schnittstelle bleibt gleich.
import 'package:sembast_web/sembast_web.dart';

import 'settings_store.dart';

/// Lokale Ablage als Dokumente. Kein SQL, weil ohnehin im Speicher gefiltert
/// wird und die Menge klein bleibt (siehe Plan, Abschnitt 7).
class SembastPlaceStore implements PlaceStore, SettingsStore {
  SembastPlaceStore._(this._db);

  static Future<SembastPlaceStore> open([String name = 'open_maps.db']) async {
    final db = await databaseFactoryWeb.openDatabase(name);
    final store = SembastPlaceStore._(db);
    store._emit();
    return store;
  }

  final Database _db;
  static final _places = stringMapStoreFactory.store('places');
  static final _lists = stringMapStoreFactory.store('lists');
  static final _settings = StoreRef<String, String>('settings');
  final _changes = StreamController<List<Place>>.broadcast();

  @override
  Future<String?> read(String key) => _settings.record(key).get(_db);

  @override
  Future<void> write(String key, String value) async {
    await _settings.record(key).put(_db, value);
  }

  Future<void> _emit() async {
    if (_changes.isClosed) return;
    _changes.add(await all());
  }

  @override
  Stream<List<Place>> watch() => _changes.stream;

  @override
  Future<List<Place>> all({bool includeDeleted = false}) async {
    final rows = await _places.find(
      _db,
      finder: Finder(sortOrders: [SortOrder('updatedAt', false)]),
    );
    final places =
        rows.map((r) => Place.tryFromJson(r.value)).whereType<Place>().toList();
    if (includeDeleted) return places;
    return places.where((p) => !p.isDeleted).toList();
  }

  @override
  Future<Place?> byId(String id) async {
    final row = await _places.record(id).get(_db);
    return Place.tryFromJson(row);
  }

  @override
  Future<void> save(Place place) async {
    await _places.record(place.id).put(_db, place.toJson());
    await _emit();
  }

  @override
  Future<void> remove(String id) async {
    final current = await byId(id);
    if (current == null) return;
    await save(current.copyWith(deletedAt: DateTime.now().toUtc()));
  }

  @override
  Future<List<PlaceList>> lists() async {
    final rows = await _lists.find(
      _db,
      finder: Finder(sortOrders: [SortOrder('sort')]),
    );
    return rows
        .map((r) => PlaceList.tryFromJson(r.value))
        .whereType<PlaceList>()
        .toList();
  }

  @override
  Future<void> saveList(PlaceList list) async {
    await _lists.record(list.id).put(_db, list.toJson());
  }

  @override
  Future<void> close() async {
    await _changes.close();
    await _db.close();
  }
}

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:open_maps_core/open_maps_core.dart';
// honey: web-only — sembast_web, der Browser ist die einzige Plattform im Repo;
// databaseFactoryIo erst, wenn ein natives Ziel dazukommt.
import 'package:sembast_web/sembast_web.dart';

import 'settings_store.dart';

/// Lokale Ablage als Dokumente. Kein SQL, weil ohnehin im Speicher gefiltert
/// wird und die Menge klein bleibt.
class SembastPlaceStore implements PlaceStore, SettingsStore {
  SembastPlaceStore._(this._db);

  /// Name der IndexedDB-Ablage. Für die Vorschau setzt der Bau
  /// `--dart-define=OPEN_MAPS_DB=open_maps_preview.db`, damit Test- und
  /// Produktionsdaten im selben Browser getrennt bleiben.
  static const defaultDatabaseName = String.fromEnvironment(
    'OPEN_MAPS_DB',
    defaultValue: 'open_maps.db',
  );

  static Future<SembastPlaceStore> open([String? name]) async {
    final db = await databaseFactoryWeb.openDatabase(
      name ?? defaultDatabaseName,
    );
    final store = SembastPlaceStore._(db);
    await store._emit();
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
    final places = <Place>[];
    for (final row in rows) {
      try {
        final place = Place.tryFromJson(row.value);
        if (place != null) places.add(place);
      } on TypeError {
        // Eine unlesbare Zeile bleibt liegen; sie darf den Start nicht
        // verhindern. Sonst fehlt der App bei einem falsch typisierten Feld
        // die ganze Liste, und sie bleibt im Ladezustand stehen.
        debugPrint('Unlesbarer Ort in der Ablage: ${row.key}');
      }
    }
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
    // Lesen und Schreiben in einer Transaktion: sonst überschreibt der
    // Löschvermerk einen Bearbeitungsstand, der dazwischen gespeichert wurde.
    await _db.transaction((txn) async {
      final current = Place.tryFromJson(await _places.record(id).get(txn));
      if (current == null) return;
      await _places.record(id).put(
        txn,
        current.copyWith(deletedAt: DateTime.now().toUtc()).toJson(),
      );
    });
    await _emit();
  }

  @override
  Future<List<PlaceList>> lists() async {
    final rows = await _lists.find(
      _db,
      finder: Finder(sortOrders: [SortOrder('sort')]),
    );
    final lists = <PlaceList>[];
    for (final row in rows) {
      try {
        final list = PlaceList.tryFromJson(row.value);
        if (list != null) lists.add(list);
      } on TypeError {
        debugPrint('Unlesbare Liste in der Ablage: ${row.key}');
      }
    }
    return lists;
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

import '../model/place.dart';
import '../model/place_list.dart';

/// Lokale Ablage der eigenen Orte. In der Vorstufe lokal, später zusätzlich
/// ein Remote-Adapter – die App kennt nur diese Schnittstelle.
abstract interface class PlaceStore {
  Future<List<Place>> all({bool includeDeleted = false});

  /// Reaktiv, damit die Karte nach dem Speichern sofort aktualisiert.
  Stream<List<Place>> watch();

  Future<Place?> byId(String id);

  Future<void> save(Place place);

  /// Weiches Löschen (Tombstone), damit ein späterer Sync es mitbekommt.
  Future<void> remove(String id);

  Future<List<PlaceList>> lists();

  Future<void> saveList(PlaceList list);

  Future<void> close();
}

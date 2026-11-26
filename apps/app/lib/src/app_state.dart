import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:open_maps_core/open_maps_core.dart';

/// Gemeinsamer Zustand der App: Orte, Kartenprofil, Adapter.
/// Bewusst schmal – kein State-Management-Paket, nur ChangeNotifier.
class AppState extends ChangeNotifier {
  final PlaceStore store;
  final ProviderProfile profile;
  final SearchProvider search;
  final CategorySearchProvider? categorySearch;
  final ReviewSource reviews;
  final PoiDetailsSource details;
  final ReviewSummarySource summaries;
  final WikiSource wiki;

  AppState({
    required this.store,
    required this.profile,
    required this.search,
    this.categorySearch,
    required this.reviews,
    required this.details,
    required this.summaries,
    required this.wiki,
  });

  List<Place> places = const [];
  List<PlaceList> lists = const [];
  bool ready = false;

  StreamSubscription<List<Place>>? _sub;

  Future<void> init() async {
    places = await store.all();
    lists = await store.lists();
    ready = true;
    notifyListeners();
    _sub = store.watch().listen((next) {
      places = next;
      notifyListeners();
    });
  }

  List<Place> get active => places.where((p) => !p.isDeleted).toList();

  /// Der Ordner „Gespeichert": alles ohne eigene Zuordnung.
  List<Place> get saved => active.where((p) => p.listId == null).toList();

  /// Automatischer Ordner, unabhängig von der manuellen Zuordnung.
  List<Place> get visited => active.where((p) => p.visited).toList();

  /// Automatischer Ordner: Orte mit eigenem Stern (private Bewertung).
  List<Place> get rated => active.where((p) => p.myRating != null).toList();

  List<Place> inList(String listId) =>
      active.where((p) => p.listId == listId).toList();

  Future<PlaceList> createList(String name) async {
    int sort = 0;
    for (final list in lists) {
      if (list.sort > sort) sort = list.sort;
    }
    final created = PlaceList.create(name, sort: sort + 1);
    await store.saveList(created);
    lists = await store.lists();
    notifyListeners();
    return created;
  }

  /// `null` verschiebt zurück nach „Gespeichert".
  Future<void> moveToFolder(Place place, String? listId) =>
      save(place.copyWith(listId: listId));

  Place? byId(String id) {
    for (final p in places) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// 25 m und gleicher Name – die Duplikatregel aus dem Plan.
  Place? duplicateOf(GeoPoint point, String name) {
    final needle = normalizeSearchText(name);
    if (needle.isEmpty) return null;
    for (final p in active) {
      if (normalizeSearchText(p.name) != needle) continue;
      if (distanceMeters(point, GeoPoint(p.lat, p.lon)) < 25) return p;
    }
    return null;
  }

  List<Place> localMatches(String query) {
    final needle = normalizeSearchText(query);
    if (needle.isEmpty) return active;
    final categoryIds = matchCategories(query).map((c) => c.id).toSet();
    return active.where((p) {
      if (categoryIds.contains(p.categoryId)) return true;
      if (normalizeSearchText(p.name).contains(needle)) return true;
      if (normalizeSearchText(p.note ?? '').contains(needle)) return true;
      if (p.tags.any((t) => normalizeSearchText(t).contains(needle))) return true;
      final category = p.category;
      if (category != null && normalizeSearchText(category.de).contains(needle)) return true;
      return false;
    }).toList();
  }

  Future<void> save(Place place) => store.save(place);

  Future<void> delete(Place place) => store.remove(place.id);

  @override
  void dispose() {
    _sub?.cancel();
    store.close();
    super.dispose();
  }
}

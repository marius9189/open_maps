import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:open_maps_core/open_maps_core.dart';

/// Gemeinsamer Zustand der App: Orte, Kartenprofil, Adapter.
/// Bewusst schmal – kein State-Management-Paket, nur ChangeNotifier.
class AppState extends ChangeNotifier {
  final PlaceStore store;
  final ProviderProfile profile;
  final SearchProvider search;
  final ReviewSource reviews;
  final PoiDetailsSource details;
  final ReviewSummarySource summaries;
  final WikiSource wiki;

  AppState({
    required this.store,
    required this.profile,
    required this.search,
    required this.reviews,
    required this.details,
    required this.summaries,
    required this.wiki,
  });

  List<Place> places = const [];
  bool ready = false;

  StreamSubscription<List<Place>>? _sub;

  Future<void> init() async {
    places = await store.all();
    ready = true;
    notifyListeners();
    _sub = store.watch().listen((next) {
      places = next;
      notifyListeners();
    });
  }

  List<Place> get active => places.where((p) => !p.isDeleted).toList();

  Place? byId(String id) {
    for (final p in places) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// 25 m und gleicher Name – die Duplikatregel aus dem Plan.
  Place? duplicateOf(GeoPoint point, String name) {
    final needle = _normalize(name);
    if (needle.isEmpty) return null;
    for (final p in active) {
      if (_normalize(p.name) != needle) continue;
      if (distanceMeters(point, GeoPoint(p.lat, p.lon)) < 25) return p;
    }
    return null;
  }

  List<Place> localMatches(String query) {
    final needle = _normalize(query);
    if (needle.isEmpty) return active;
    return active.where((p) {
      if (_normalize(p.name).contains(needle)) return true;
      if (_normalize(p.note ?? '').contains(needle)) return true;
      if (p.tags.any((t) => _normalize(t).contains(needle))) return true;
      final category = p.category;
      if (category != null && _normalize(category.de).contains(needle)) return true;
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

String _normalize(String input) => input
    .toLowerCase()
    .replaceAll('ä', 'a')
    .replaceAll('ö', 'o')
    .replaceAll('ü', 'u')
    .replaceAll('ß', 'ss')
    .trim();

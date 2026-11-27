import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:open_maps_core/open_maps_core.dart';

import 'storage/settings_store.dart';
import 'reviews/published_review_store.dart';
import 'reviews/review_identity_store.dart';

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
  final SettingsStore? settings;

  /// Die eigene Bewertungs-Identität. Fehlt sie, wird nirgends ein
  /// „veröffentlichen" angeboten.
  final ReviewIdentityStore? identity;

  /// Die eigenen veröffentlichten Bewertungen, nach Subjekt.
  final PublishedReviewStore? published;

  AppState({
    required this.store,
    required this.profile,
    required this.search,
    this.categorySearch,
    required this.reviews,
    required this.details,
    required this.summaries,
    required this.wiki,
    this.settings,
    this.identity,
    this.published,
  });

  List<Place> places = const [];
  List<PlaceList> lists = const [];
  bool ready = false;

  /// `null` folgt der Systemsprache.
  Locale? locale;

  /// Ob der Wikipedia-Abschnitt in den Ortsdetails erscheint.
  bool wikiNearby = true;

  /// Ob der Abschnitt auch per Namenssuche nach Ketten sucht.
  bool wikiNameSearch = true;

  static const _localeKey = 'locale';
  static const _wikiKey = 'wikiNearby';
  static const _wikiNameKey = 'wikiNameSearch';

  StreamSubscription<List<Place>>? _sub;

  Future<void> init() async {
    final stored = await settings?.read(_localeKey);
    if (stored != null && stored.isNotEmpty && stored != 'system') {
      locale = Locale(stored);
    }
    wikiNearby = await settings?.read(_wikiKey) != 'false';
    wikiNameSearch = await settings?.read(_wikiNameKey) != 'false';
    await identity?.load();
    await published?.load();
    // Die veröffentlichten Bewertungen melden sich selbst, wenn sich etwas
    // ändert (veröffentlichen, ändern, löschen, abgleichen). Sichtbare Listen
    // bekommen es dadurch mit, ohne dass jeder Schreibweg daran denken muss.
    published?.removeListener(notifyListeners);
    published?.addListener(notifyListeners);
    // Erst hören, dann lesen: ein Schreibvorgang zwischen `all()` und dem
    // Abonnieren käme sonst nie an.
    _sub ??= store.watch().listen((next) {
      places = next;
      notifyListeners();
    });
    places = await store.all();
    lists = await store.lists();
    ready = true;
    notifyListeners();
  }

  List<Place> get active => places.where((p) => !p.isDeleted).toList();

  /// Der Ordner „Gespeichert": alles ohne eigene Zuordnung.
  List<Place> get saved => active.where((p) => p.listId == null).toList();

  /// Automatischer Ordner, unabhängig von der manuellen Zuordnung.
  List<Place> get visited => active.where((p) => p.visited).toList();

  /// Ob zu diesem Ort eine Bewertung bei Mangrove steht.
  bool isPublished(Place place) {
    final record = published?.forSubject(place.geo.build());
    return record != null && !record.isDeleted;
  }

  /// Automatischer Ordner: eigener Stern, aber nichts bei Mangrove. Was
  /// veröffentlicht ist, steht in [publishedReviews].
  List<Place> get privateRatingPlaces =>
      active.where((p) => p.myRating != null && !isPublished(p)).toList();

  /// Die eigenen Bewertungen bei Mangrove, neueste zuerst – auch die zu Orten,
  /// die hier nicht als Ort gespeichert sind (veröffentlicht aus einem POI).
  List<PublishedReview> get publishedReviews {
    final store = published;
    if (store == null) return const [];
    return store.all.where((review) => !review.isDeleted).toList()
      ..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
  }

  List<Place> inList(String listId) =>
      active.where((p) => p.listId == listId).toList();

  /// Sprache wechseln; `null` bedeutet wieder Systemsprache.
  Future<void> setLocale(Locale? next) async {
    locale = next;
    await settings?.write(_localeKey, next?.languageCode ?? 'system');
    notifyListeners();
  }

  /// Wikipedia-Abschnitt in den Ortsdetails ein- oder ausblenden.
  Future<void> setWikiNearby(bool next) async {
    wikiNearby = next;
    await settings?.write(_wikiKey, next ? 'true' : 'false');
    notifyListeners();
  }

  /// Namenssuche der Wikipedia ein- oder ausschalten.
  Future<void> setWikiNameSearch(bool next) async {
    wikiNameSearch = next;
    await settings?.write(_wikiNameKey, next ? 'true' : 'false');
    notifyListeners();
  }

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

  /// [categoryLabel] liefert den sichtbaren Kategorienamen in der aktuellen
  /// Sprache; ohne Angabe wird die Kategorie-ID durchsucht.
  List<Place> localMatches(
    String query, {
    String Function(String id)? categoryLabel,
  }) {
    final needle = normalizeSearchText(query);
    if (needle.isEmpty) return active;
    final categoryIds = matchCategories(
      query,
      label: categoryLabel,
    ).map((c) => c.id).toSet();
    return active.where((p) {
      if (categoryIds.contains(p.categoryId)) return true;
      if (normalizeSearchText(p.name).contains(needle)) return true;
      if (normalizeSearchText(p.note ?? '').contains(needle)) return true;
      if (p.tags.any((t) => normalizeSearchText(t).contains(needle))) return true;
      final category = p.category;
      if (category != null &&
          normalizeSearchText(categoryLabel?.call(category.id) ?? category.id)
              .contains(needle)) {
        return true;
      }
      return false;
    }).toList();
  }

  Future<void> save(Place place) => store.save(place);

  Future<void> delete(Place place) => store.remove(place.id);

  @override
  void dispose() {
    // Beides ist asynchron; nach `super.dispose()` läuft ohnehin nichts mehr,
    // deshalb ausdrücklich ohne Warten – aber nicht ohne Fehlerpfad.
    unawaited(_sub?.cancel());
    published?.removeListener(notifyListeners);
    unawaited(store.close().catchError((Object error) {
      debugPrint('Ablage nicht geschlossen: $error');
    }));
    super.dispose();
  }
}

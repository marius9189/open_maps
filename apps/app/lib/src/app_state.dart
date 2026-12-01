import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:open_maps_core/open_maps_core.dart';

import 'storage/settings_store.dart';
import 'reviews/published_review_store.dart';
import 'reviews/review_identity_store.dart';
import 'config/services.dart';
import 'osm/osm_auth.dart';
import 'reports/osm_notes.dart';
import 'reports/poi_report_store.dart';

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

  /// Adressen der fremden Dienste; Oberflächen bauen daraus ihre Links.
  final Services services;

  /// Die eigene Bewertungs-Identität. Fehlt sie, wird nirgends ein
  /// „veröffentlichen" angeboten.
  final ReviewIdentityStore? identity;

  /// Die eigenen veröffentlichten Bewertungen, nach Subjekt.
  final PublishedReviewStore? published;

  /// Die eigenen Meldungen an OpenStreetMap.
  final PoiReportStore? reports;

  /// Die OSM-Anmeldung. Ohne konfigurierte Anwendung bleibt sie aus; anonyme
  /// Meldungen funktionieren trotzdem.
  final OsmAuth? osm;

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
    this.services = const Services(),
    this.identity,
    this.published,
    this.reports,
    this.osm,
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

  /// Ob Bewertungspunkte auf der Karte erscheinen, auch wenn OSM dort keinen
  /// POI (mehr) kennt. Abschaltbar, weil es die Karte füllen kann.
  bool showReviewPoints = true;

  /// Ob vor einer anonymen Meldung an OSM nach einer Anmeldung gefragt wird.
  /// „Nie mehr fragen" setzt das auf `false`; der Schalter in den Einstellungen
  /// holt es zurück.
  bool osmAskBeforeAnonymous = true;

  /// Name des zuletzt verknüpften OSM-Kontos – nur Anzeige und Export-Hinweis.
  String? osmUsername;

  static const _localeKey = 'locale';
  static const _wikiKey = 'wikiNearby';
  static const _wikiNameKey = 'wikiNameSearch';
  static const _reviewPointsKey = 'map.reviewPoints';
  static const _osmAskKey = 'osm.ask';
  static const _osmUsernameKey = 'osm.username';

  StreamSubscription<List<Place>>? _sub;

  Future<void> init() async {
    final stored = await settings?.read(_localeKey);
    if (stored != null && stored.isNotEmpty && stored != 'system') {
      locale = Locale(stored);
    }
    wikiNearby = await settings?.read(_wikiKey) != 'false';
    wikiNameSearch = await settings?.read(_wikiNameKey) != 'false';
    showReviewPoints = await settings?.read(_reviewPointsKey) != 'false';
    osmAskBeforeAnonymous = await settings?.read(_osmAskKey) != 'false';
    osmUsername = await settings?.read(_osmUsernameKey);
    if (osmUsername != null && osmUsername!.isEmpty) osmUsername = null;
    await identity?.load();
    await published?.load();
    await reports?.load();
    await osm?.load();
    osm?.removeListener(notifyListeners);
    osm?.addListener(notifyListeners);
    reports?.removeListener(notifyListeners);
    reports?.addListener(notifyListeners);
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

  /// Bewertungspunkte auf der Karte ein- oder ausblenden.
  Future<void> setShowReviewPoints(bool next) async {
    showReviewPoints = next;
    await settings?.write(_reviewPointsKey, next ? 'true' : 'false');
    notifyListeners();
  }

  /// Ob vor einer anonymen Meldung nach dem OSM-Konto gefragt wird.
  Future<void> setOsmAskBeforeAnonymous(bool next) async {
    osmAskBeforeAnonymous = next;
    await settings?.write(_osmAskKey, next ? 'true' : 'false');
    notifyListeners();
  }

  /// Der zuletzt verknüpfte OSM-Name als Hinweis – vom Login oder vom Import.
  Future<void> setOsmUsernameHint(String? name) async {
    osmUsername = name == null || name.isEmpty ? null : name;
    await settings?.write(_osmUsernameKey, osmUsername ?? '');
    notifyListeners();
  }

  /// Die jüngste Meldung zu diesem POI bzw. eigenen Ort.
  PoiReport? reportFor({String? osmRef, String? placeId}) =>
      reports?.forPoi(osmRef: osmRef, placeId: placeId);

  Future<PoiReport> sendReport(PoiReport report, String locale) async {
    final store = reports;
    if (store == null) throw StateError('Keine Meldungsablage');
    try {
      return await store.send(report, locale: locale);
    } on OsmNotesException catch (error) {
      // 401 heißt: das gespeicherte Token gilt nicht mehr. Wegwerfen, damit der
      // nächste Versuch nicht mit einer toten Anmeldung scheitert.
      if (error.statusCode == 401) await osm?.invalidate();
      rethrow;
    }
  }

  /// Ausblenden betrifft Karte und Suche, nicht die Listen.
  Future<void> setHiddenOnMap(Place place, bool hidden) =>
      save(place.copyWith(hiddenOnMap: hidden));

  /// Der aktuelle Bestand als ein Dokument – dieselbe Form, die später der
  /// WebDAV-Sync verschlüsselt ablegt. Grabsteine bleiben darin, damit ein
  /// Löschen auf einem anderen Gerät ankommt.
  Future<UserDataDocument> collectUserData({
    bool includeIdentity = true,
  }) async {
    return UserDataDocument(
      exportedAt: DateTime.now().toUtc(),
      places: await store.all(includeDeleted: true),
      lists: await store.lists(),
      reports: reports?.all ?? const [],
      settings: UserSettings(
        locale: locale?.languageCode,
        wikiNearby: wikiNearby,
        wikiNameSearch: wikiNameSearch,
        nickname: identity?.nickname,
        osmAskBeforeAnonymous: osmAskBeforeAnonymous,
        osmUsername: osm?.username ?? osmUsername,
        showReviewPoints: showReviewPoints,
      ),
      identity: includeIdentity ? identity?.exportVault() : null,
    );
  }

  /// Was [importUserData] übernehmen würde, ohne schon zu schreiben. Die
  /// Oberfläche fragt damit vor jedem Überschreiben nach.
  Future<UserDataImportPreview> previewUserData(
    UserDataDocument document,
  ) async {
    final currentPlaces = await store.all(includeDeleted: true);
    final currentLists = await store.lists();
    final merge = UserDataMerge.of(
      incoming: document,
      currentPlaces: currentPlaces,
      currentLists: currentLists,
      currentReports: reports?.all ?? const [],
    );

    final incomingVault = document.identity;
    final current = identity?.fingerprint;
    final incoming = incomingVault == null
        ? null
        : _fingerprintOfVault(incomingVault);
    final settings = document.settings;
    final settingsChange =
        settings.locale != locale?.languageCode ||
        settings.wikiNearby != wikiNearby ||
        settings.wikiNameSearch != wikiNameSearch ||
        settings.nickname != identity?.nickname ||
        settings.osmAskBeforeAnonymous != osmAskBeforeAnonymous ||
        settings.osmUsername != (osm?.username ?? osmUsername) ||
        settings.showReviewPoints != showReviewPoints;

    return UserDataImportPreview(
      merge: merge,
      hasIdentityInFile: incomingVault != null,
      addsIdentity: incomingVault != null && current == null,
      replacesIdentity:
          incomingVault != null && current != null && incoming != current,
      settingsChange: settingsChange,
    );
  }

  /// Übernimmt ein eingelesenes Dokument. Je Eintrag gewinnt die jüngere
  /// Fassung; was hier neuer ist, bleibt. [importIdentity] `false` lässt den
  /// Signaturschlüssel aus der Datei bewusst liegen.
  Future<UserDataImportResult> importUserData(
    UserDataDocument document, {
    bool importIdentity = true,
    ReviewIdentity? unlockedIdentity,
  }) async {
    final merge = UserDataMerge.of(
      incoming: document,
      currentPlaces: await store.all(includeDeleted: true),
      currentLists: await store.lists(),
      currentReports: reports?.all ?? const [],
    );
    for (final place in merge.places) {
      await store.save(place);
    }
    for (final list in merge.lists) {
      await store.saveList(list);
    }
    await reports?.saveAll(merge.reports);

    final settings = document.settings;
    await setLocale(settings.locale == null ? null : Locale(settings.locale!));
    await setWikiNearby(settings.wikiNearby);
    await setWikiNameSearch(settings.wikiNameSearch);
    await setOsmAskBeforeAnonymous(settings.osmAskBeforeAnonymous);
    await setShowReviewPoints(settings.showReviewPoints);
    // Nur der Name, nie das Token: nach einem Import heißt es „bitte erneut
    // anmelden", nicht „angemeldet". Fehlt der Name in der Datei, wird auch
    // der lokale Hinweis geleert – sonst meldet die Vorschau eine Änderung,
    // die der Import nicht vornimmt.
    await setOsmUsernameHint(settings.osmUsername);
    await identity?.setNickname(settings.nickname);

    var identityInstalled = false;
    final vault = document.identity;
    final identityStore = identity;
    if (importIdentity && vault != null && identityStore != null) {
      final current = identityStore.fingerprint;
      final incoming = _fingerprintOfVault(vault);
      if (current == null || incoming != current) {
        await identityStore.installVault(
          vault,
          replaceExisting: true,
          unlocked: unlockedIdentity,
        );
        identityInstalled = true;
        // Ein anderer Schlüssel macht die gemerkten Signaturen unbrauchbar.
        if (current != null) await published?.clear();
      } else if (unlockedIdentity != null) {
        // Derselbe Schlüssel liegt schon da, war aber gesperrt: die beim
        // Import geprüfte Passphrase spart das zweite Entsperren.
        identityStore.adoptUnlocked(unlockedIdentity);
      }
    }

    places = await store.all();
    lists = await store.lists();
    notifyListeners();
    return UserDataImportResult(
      placesSaved: merge.places.length,
      placesKept: merge.placesKept,
      listsSaved: merge.lists.length,
      listsKept: merge.listsKept,
      reportsSaved: merge.reports.length,
      reportsKept: merge.reportsKept,
      identityInstalled: identityInstalled,
    );
  }

  static String? _fingerprintOfVault(Map<String, dynamic> vault) {
    final kid = IdentityVault.kidOf(vault);
    if (kid == null) return null;
    try {
      return ReviewIdentity.fingerprintOfPem(kid);
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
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
    reports?.removeListener(notifyListeners);
    osm?.removeListener(notifyListeners);
    unawaited(store.close().catchError((Object error) {
      debugPrint('Ablage nicht geschlossen: $error');
    }));
    super.dispose();
  }
}

/// Ergebnis eines Datenimports für die Rückmeldung im Einstellungsblatt.
class UserDataImportResult {
  const UserDataImportResult({
    required this.placesSaved,
    required this.placesKept,
    required this.listsSaved,
    required this.listsKept,
    this.reportsSaved = 0,
    this.reportsKept = 0,
    required this.identityInstalled,
  });

  final int placesSaved;
  final int placesKept;
  final int listsSaved;
  final int listsKept;
  final int reportsSaved;
  final int reportsKept;
  final bool identityInstalled;

  int get saved => placesSaved + listsSaved + reportsSaved;
  int get kept => placesKept + listsKept + reportsKept;
}

/// Vorschau vor dem Schreiben: was neu dazukommt, was ersetzt wird und ob der
/// Signaturschlüssel betroffen ist.
class UserDataImportPreview {
  const UserDataImportPreview({
    required this.merge,
    required this.hasIdentityInFile,
    required this.addsIdentity,
    required this.replacesIdentity,
    required this.settingsChange,
  });

  final UserDataMerge merge;

  /// Ob die Datei einen Signaturschlüssel enthält – auch wenn er derselbe ist
  /// wie der lokale.
  final bool hasIdentityInFile;
  final bool addsIdentity;
  final bool replacesIdentity;
  final bool settingsChange;

  int get saved =>
      merge.places.length + merge.lists.length + merge.reports.length;
  int get kept => merge.placesKept + merge.listsKept + merge.reportsKept;
  int get overwritten =>
      merge.placesOverwritten +
      merge.listsOverwritten +
      merge.reportsOverwritten;

  bool get needsConfirmation =>
      saved > 0 || hasIdentityInFile || settingsChange;
}

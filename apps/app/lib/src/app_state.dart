import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:open_maps_core/open_maps_core.dart';

import 'storage/settings_store.dart';
import 'reviews/published_review_store.dart';
import 'reviews/review_identity_store.dart';
import 'config/map_styles.dart';
import 'config/service_overrides.dart';
import 'config/service_probe.dart';
import 'config/services.dart';
import 'osm/osm_auth.dart';
import 'places/folder_points.dart';
import 'reports/osm_notes.dart';
import 'reports/poi_report_store.dart';

/// Gemeinsamer Zustand der App: Orte, Kartenprofil, Adapter.
/// Bewusst schmal – kein State-Management-Paket, nur ChangeNotifier.
class AppState extends ChangeNotifier {
  final PlaceStore store;

  /// Der gerade geladene Kartenstil. Austauschbar; [defaultProfile] bleibt die
  /// Vorgabe für „Zurücksetzen".
  ProviderProfile profile;

  /// Das mitgelieferte Kartenprofil. Ändert sich nie.
  final ProviderProfile defaultProfile;

  final SearchProvider search;
  final CategorySearchProvider? categorySearch;
  final ReviewSource reviews;
  final PoiDetailsSource details;
  final ReviewSummarySource summaries;
  final WikiSource wiki;
  final SettingsStore? settings;

  /// Adressen der fremden Dienste; Oberflächen bauen daraus ihre Links.
  /// Dasselbe Objekt steckt in allen Adaptern, deshalb wirkt ein Wechsel
  /// sofort.
  Services services;

  /// Prüft eine Adresse, bevor sie übernommen wird. In Tests injizierbar.
  final ServiceProbe probe;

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
    required ProviderProfile profile,
    required this.search,
    this.categorySearch,
    required this.reviews,
    required this.details,
    required this.summaries,
    required this.wiki,
    this.settings,
    Services? services,
    ServiceProbe? probe,
    this.identity,
    this.published,
    this.reports,
    this.osm,
  })  : profile = profile,
        defaultProfile = profile,
        services = services ?? Services(),
        probe = probe ?? ServiceProbe();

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

  /// Ordner aus „Meine Orte", deren Punkte auf der Karte erscheinen. Fehlt ein
  /// Ordner hier, ist er sichtbar; nur ausgeblendete Ordner stehen mit `false`
  /// darin.
  Map<String, bool> folderPoints = const {};

  /// Ob vor einer anonymen Meldung an OSM nach einer Anmeldung gefragt wird.
  /// „Nie mehr fragen" setzt das auf `false`; der Schalter in den Einstellungen
  /// holt es zurück.
  bool osmAskBeforeAnonymous = true;

  /// Ob die App nach der eingestellten Zahl Bewertungen je ID eine neue ID
  /// vorschlägt.
  bool preventProfiling = false;

  /// Wie viele Bewertungen eine ID ansammeln darf, bevor gefragt wird.
  int reviewsPerIdentity = 7;

  /// Name des zuletzt verknüpften OSM-Kontos – nur Anzeige und Export-Hinweis.
  String? osmUsername;

  static const _localeKey = 'locale';
  static const _wikiKey = 'wikiNearby';
  static const _wikiNameKey = 'wikiNameSearch';
  static const _reviewPointsKey = 'map.reviewPoints';
  static const _folderPointsKey = 'map.folderPoints';
  static const _osmAskKey = 'osm.ask';
  static const _osmUsernameKey = 'osm.username';
  static const _preventProfilingKey = 'reviews.preventProfiling';
  static const _reviewsPerIdentityKey = 'reviews.perIdentity';
  static const _servicesKey = 'services.overrides';

  StreamSubscription<List<Place>>? _sub;

  Future<void> init() async {
    final stored = await settings?.read(_localeKey);
    if (stored != null && stored.isNotEmpty && stored != 'system') {
      locale = Locale(stored);
    }
    wikiNearby = await settings?.read(_wikiKey) != 'false';
    wikiNameSearch = await settings?.read(_wikiNameKey) != 'false';
    showReviewPoints = await settings?.read(_reviewPointsKey) != 'false';
    folderPoints = _readFolderPoints(await settings?.read(_folderPointsKey));
    osmAskBeforeAnonymous = await settings?.read(_osmAskKey) != 'false';
    preventProfiling =
        await settings?.read(_preventProfilingKey) == 'true';
    reviewsPerIdentity =
        (int.tryParse(await settings?.read(_reviewsPerIdentityKey) ?? '') ?? 7)
            .clamp(2, 100);
    osmUsername = await settings?.read(_osmUsernameKey);
    if (osmUsername != null && osmUsername!.isEmpty) osmUsername = null;
    // Vor dem ersten Netzaufruf: die Adressen aus den Einstellungen gelten.
    await _loadServiceOverrides();
    await identity?.load();
    await published?.load();
    await published?.adoptLegacy(identity?.oldestFingerprint);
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

  /// Punkte eines Ordners auf der Karte ein- oder ausblenden.
  Future<void> setFolderPoints(String key, bool next) async {
    final updated = Map<String, bool>.of(folderPoints);
    if (next) {
      // Sichtbar ist die Vorgabe; dann braucht der Eintrag nicht zu bleiben.
      updated.remove(key);
    } else {
      updated[key] = false;
    }
    folderPoints = updated;
    await settings?.write(_folderPointsKey, jsonEncode(updated));
    notifyListeners();
  }

  bool isFolderPointsEnabled(String key) => folderPoints[key] != false;

  /// Die eingeschalteten Ordner für Karte und Suche: alle bekannten Ordner
  /// außer den ausdrücklich ausgeblendeten.
  Set<String> get enabledFolderKeys {
    final all = <String>{
      savedFolderKey,
      visitedFolderKey,
      publishedFolderKey,
      privateFolderKey,
      for (final list in lists) list.id,
    };
    return {
      for (final key in all)
        if (isFolderPointsEnabled(key)) key,
    };
  }

  /// Liest die gespeicherte Auswahl; defekte oder fremde Werte fallen weg.
  static Map<String, bool> _readFolderPoints(String? raw) {
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      return {
        for (final entry in decoded.entries)
          if (entry.key is String && entry.value is bool)
            entry.key as String: entry.value as bool,
      };
    } on FormatException {
      return const {};
    }
  }

  /// Übernimmt die Auswahl aus einem Import – auch das Ausschalten von
  /// Ordnern, die lokal an waren.
  Future<void> _replaceFolderPoints(Map<String, bool> next) async {
    folderPoints = Map<String, bool>.of(next);
    await settings?.write(_folderPointsKey, jsonEncode(folderPoints));
    notifyListeners();
  }

  /// Ob vor einer anonymen Meldung nach dem OSM-Konto gefragt wird.
  Future<void> setOsmAskBeforeAnonymous(bool next) async {
    osmAskBeforeAnonymous = next;
    await settings?.write(_osmAskKey, next ? 'true' : 'false');
    notifyListeners();
  }

  /// Ob die App nach der eingestellten Zahl Bewertungen je ID eine neue ID
  /// vorschlägt.
  Future<void> setPreventProfiling(bool next) async {
    preventProfiling = next;
    await settings?.write(_preventProfilingKey, next ? 'true' : 'false');
    notifyListeners();
  }

  /// Wie viele Bewertungen eine ID ansammeln darf, bevor gefragt wird.
  Future<void> setReviewsPerIdentity(int next) async {
    reviewsPerIdentity = next.clamp(2, 100);
    await settings?.write(_reviewsPerIdentityKey, '$reviewsPerIdentity');
    notifyListeners();
  }

  /// Der zuletzt verknüpfte OSM-Name als Hinweis – vom Login oder vom Import.
  Future<void> setOsmUsernameHint(String? name) async {
    osmUsername = name == null || name.isEmpty ? null : name;
    await settings?.write(_osmUsernameKey, osmUsername ?? '');
    notifyListeners();
  }

  /// `true`, wenn ein OSM-Zugangstoken liegt. Ein Serverwechsel würde ihn
  /// verwerfen und braucht deshalb eine ausdrückliche Zustimmung.
  bool get osmSignedIn => osm?.isSignedIn ?? false;

  Future<void> _loadServiceOverrides() async {
    final raw = await settings?.read(_servicesKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final parsed = ServiceOverrides.tryFromJson(jsonDecode(raw));
      if (parsed == null) return;
      services.applyOverrides(services.normalizeOverrides(parsed));
      profile = MapStyles.profileFor(
        defaultProfile,
        parsed.mapStyle,
        missingAttribution: parsed.mapAttribution ?? '',
      );
    } on FormatException {
      // Beschädigter Eintrag: die Vorgabe gilt, der nächste Speichervorgang
      // schreibt einen sauberen Stand.
    }
  }

  Future<void> _saveServiceOverrides(ServiceOverrides overrides) async {
    final store = settings;
    if (store == null) return;
    await store.write(
      _servicesKey,
      overrides.isEmpty ? '' : jsonEncode(overrides.toJson()),
    );
  }

  /// Übernimmt die Adressen einer Quelle – nur nach bestandener Prüfung durch
  /// die Oberfläche.
  ///
  /// Ein Wechsel der OSM-Adressen meldet ab. Ohne [signOutConfirmed] und ohne
  /// offene Zustimmung passiert nichts; der Rückgabewert ist dann `false`.
  Future<bool> applyService(
    ServiceSource source,
    ServiceOverrides candidate, {
    bool signOutConfirmed = false,
  }) {
    return _applyServiceOverrides(
      services.overrides.merge(source, candidate),
      signOutConfirmed: signOutConfirmed,
    );
  }

  /// Zurück auf die Vorgabe des Baus, samt derselben Abmelderegel.
  Future<bool> resetService(
    ServiceSource source, {
    bool signOutConfirmed = false,
  }) {
    return _applyServiceOverrides(
      services.overrides.without(source),
      signOutConfirmed: signOutConfirmed,
    );
  }

  Future<bool> _applyServiceOverrides(
    ServiceOverrides next, {
    bool signOutConfirmed = false,
  }) async {
    final normalized = services.normalizeOverrides(next);
    final beforeOsm = services.osm;
    final beforeMangrove = services.mangroveBase;
    final beforeStyle = services.overrides.mapStyle;
    final afterOsm = Services.withOverrides(normalized).osm;
    final osmChanged = beforeOsm.webBase != afterOsm.webBase ||
        beforeOsm.apiBase != afterOsm.apiBase;
    if (osmChanged && osmSignedIn && !signOutConfirmed) return false;

    if (osmChanged) {
      // Vor dem Umschalten abmelden: der Widerruf muss den **alten** Server
      // treffen, nicht den neuen. Erst nach der Zustimmung des Nutzers wird
      // das Token verworfen; der Widerruf ist eine Höflichkeit und darf den
      // Wechsel nicht aufhalten.
      await osm?.signOut();
    }
    services.applyOverrides(normalized);
    await _saveServiceOverrides(normalized);

    if (osmChanged) {
      await setOsmUsernameHint(null);
    }
    if (beforeMangrove != services.mangroveBase) {
      // Die veröffentlichten Bewertungen stammen vom alten Server.
      await published?.clear();
    }
    if (beforeStyle != normalized.mapStyle) {
      profile = MapStyles.profileFor(
        defaultProfile,
        normalized.mapStyle,
        missingAttribution: normalized.mapAttribution ?? '',
      );
    }
    notifyListeners();
    return true;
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

  /// Der aktuelle Bestand als ein Dokument – dieselbe Form, die der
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
        osmAskBeforeAnonymous: osmAskBeforeAnonymous,
        osmUsername: osm?.username ?? osmUsername,
        showReviewPoints: showReviewPoints,
        preventProfiling: preventProfiling,
        reviewsPerIdentity: reviewsPerIdentity,
        folderPoints: Map<String, bool>.of(folderPoints),
        serviceOverrides: services.overrides.toJson(),
      ),
      identities:
          includeIdentity ? (identity?.exportVaults() ?? const []) : const [],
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

    final incomingVaults = document.identities;
    final currentPrints = identity?.fingerprints ?? const <String>{};
    final incomingPrints = <String>{};
    for (final vault in incomingVaults) {
      final fingerprint = _fingerprintOfVault(vault);
      if (fingerprint != null) incomingPrints.add(fingerprint);
    }
    final addedIdentities = incomingPrints.difference(currentPrints);
    final settings = document.settings;
    final includeSettings = document.includeSettings;
    final incomingOverrides =
        ServiceOverrides.tryFromJson(settings.serviceOverrides) ??
            const ServiceOverrides();
    final nextOverrides = services.normalizeOverrides(incomingOverrides);
    final servicesChange = includeSettings &&
        jsonEncode(nextOverrides.toJson()) !=
            jsonEncode(services.overrides.toJson());
    final nextOsm = Services.withOverrides(nextOverrides).osm;
    final currentOsm = services.osm;
    final osmSignOut = includeSettings &&
        osmSignedIn &&
        (nextOsm.webBase != currentOsm.webBase ||
            nextOsm.apiBase != currentOsm.apiBase);
    final settingsChange = includeSettings &&
        (settings.locale != locale?.languageCode ||
            settings.wikiNearby != wikiNearby ||
            settings.wikiNameSearch != wikiNameSearch ||
            settings.osmAskBeforeAnonymous != osmAskBeforeAnonymous ||
            settings.osmUsername != (osm?.username ?? osmUsername) ||
            settings.showReviewPoints != showReviewPoints ||
            settings.folderPoints.length != folderPoints.length ||
            settings.folderPoints.entries.any(
                  (entry) => folderPoints[entry.key] != entry.value,
                ) ||
            settings.preventProfiling != preventProfiling ||
            settings.reviewsPerIdentity != reviewsPerIdentity ||
            servicesChange);

    return UserDataImportPreview(
      merge: merge,
      hasIdentityInFile: incomingVaults.isNotEmpty,
      addsIdentity: addedIdentities.isNotEmpty,
      settingsChange: settingsChange,
      osmSignOut: osmSignOut,
      rejectedIdentities: document.rejectedIdentities,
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

    if (document.includeSettings) {
      final settings = document.settings;
      await setLocale(settings.locale == null ? null : Locale(settings.locale!));
      await setWikiNearby(settings.wikiNearby);
      await setWikiNameSearch(settings.wikiNameSearch);
      await setOsmAskBeforeAnonymous(settings.osmAskBeforeAnonymous);
      await setShowReviewPoints(settings.showReviewPoints);
      await _replaceFolderPoints(settings.folderPoints);
      await setPreventProfiling(settings.preventProfiling);
      await setReviewsPerIdentity(settings.reviewsPerIdentity);
      // Adressen aus der Datei: syntaktisch geprüft, aber bewusst nicht
      // getestet – ein Import darf offline funktionieren. Wechselt die
      // OSM-Adresse, ist die Anmeldung danach weg; die Vorschau sagt das
      // vorher.
      await _applyServiceOverrides(
        ServiceOverrides.tryFromJson(settings.serviceOverrides) ??
            const ServiceOverrides(),
        signOutConfirmed: true,
      );
      // Nur der Name, nie das Token: nach einem Import heißt es „bitte erneut
      // anmelden", nicht „angemeldet". Fehlt der Name in der Datei, wird auch
      // der lokale Hinweis geleert – sonst meldet die Vorschau eine Änderung,
      // die der Import nicht vornimmt.
      await setOsmUsernameHint(settings.osmUsername);
    }

    var identityInstalled = false;
    final identityStore = identity;
    if (importIdentity &&
        document.identities.isNotEmpty &&
        identityStore != null) {
      final added = await identityStore.installVaults(
        document.identities,
        unlocked: unlockedIdentity,
      );
      identityInstalled = added > 0;
      // Ein hinzugefügter Schlüssel macht keine vorhandene Signatur
      // ungültig: die Bewertungen tragen ihre signierende ID selbst.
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

  /// 25 m und gleicher Name – die Duplikatregel.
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
    required this.settingsChange,
    this.osmSignOut = false,
    this.rejectedIdentities = 0,
  });

  final UserDataMerge merge;

  /// Ob die Datei einen Signaturschlüssel enthält – auch wenn er derselbe ist
  /// wie der lokale.
  final bool hasIdentityInFile;
  final bool addsIdentity;
  final bool settingsChange;

  /// Wie viele IDs in der Datei beschädigt oder über der Obergrenze waren.
  final int rejectedIdentities;

  /// Die Datei nennt einen anderen OSM-Server, und es liegt ein Token: der
  /// Import meldet dabei ab.
  final bool osmSignOut;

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

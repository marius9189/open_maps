import 'dart:async';
import 'dart:math' show Point;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_state.dart';
import '../categories.dart';
import '../config/service_overrides.dart';
import '../location/location_tracker.dart';
import '../osm/osm_history.dart';
import 'map_pointer.dart';
import 'review_points.dart';
import '../places/detail_sheets.dart';
import '../places/folder_points.dart';
import '../places/place_editor.dart';
import '../places/places_list_sheet.dart';
import '../reviews/mangrove_reviews.dart';
import '../settings/settings_sheet.dart';
import '../sync/sync_controller.dart';
import '../widgets/stars.dart';
import 'context_gestures_stub.dart'
    if (dart.library.js_interop) 'context_gestures_web.dart';

class MapPage extends StatefulWidget {
  const MapPage({super.key, required this.state, this.sync});

  final AppState state;
  final SyncController? sync;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  static const _placesSource = 'my-places';
  static const _placesLayer = 'my-places-circle';
  static const _resultsSource = 'search-results';
  static const _positionSource = 'my-position';
  static const _detailSource = 'detail-point';
  static const _reviewsSource = 'mangrove-review-points';
  static const _reviewsLayer = 'mangrove-review-points-circle';
  static const _reviewsStar = 'mangrove-review-points-star';
  static const _reviewsLabel = 'mangrove-review-points-label';

  MapLibreMapController? _controller;
  bool _styleReady = false;
  /// Der Stil kam nach [styleLoadTimeout] nicht: statt ewig zu drehen, wird
  /// ein erneuter Versuch angeboten.
  bool _styleSlow = false;
  Timer? _styleTimer;
  int _mapAttempt = 0;

  /// Der Stil, mit dem die laufende Karte gebaut wurde. Wechselt er in den
  /// Einstellungen, wird die Karte neu aufgebaut.
  late String _appliedStyle;

  /// Kamera vor einem Stilwechsel; das neue Widget startet dort, statt in
  /// Hannover.
  CameraPosition? _pendingCamera;
  void Function()? _removeContextGestures;
  static const styleLoadTimeout = Duration(seconds: 20);
  List<String> _poiLayers = const [];

  final _tracker = const GeolocatorLocationTracker();
  StreamSubscription<GeoPoint>? _positionSub;
  GeoPoint? _position;
  bool _locationDenied = false;

  final _mapKey = GlobalKey();

  /// Bedienfeld über der Karte (Suche, Chips, Trefferliste). Seine Höhe
  /// bestimmt, welcher Kartenbereich sichtbar bleibt.
  final _panelKey = GlobalKey();

  bool _modalOpen = false;

  /// Das Overlay, in dem das Detail-Blatt liegt (siehe `build`).
  final GlobalKey<OverlayState> _detailOverlayKey = GlobalKey<OverlayState>();

  /// Einmal gebaut und behalten. Wird das Widget bei jedem Neubau der Seite neu
  /// erzeugt, hängt sich das ganze Blatt daran und seine Abschnitte bauen
  /// sichtbar neu – ein einmaliges Widget lässt Flutter den Teilbaum
  /// unangetastet.
  late final Widget _detailLayer = Overlay(
    key: _detailOverlayKey,
    initialEntries: [
      OverlayEntry(builder: (_) => const SizedBox.expand()),
    ],
  );

  OverlayState? get _detailOverlayState => _detailOverlayKey.currentState;

  /// Die Karte wird gerade bewegt. Detail-Blätter klappen dann auf ihre
  /// Kopfzeile zusammen, damit Karte und Details parallel bedienbar bleiben.
  final _cameraMoving = ValueNotifier<bool>(false);

  /// Zeiger liegt über einem Bedienfeld (Suche, Trefferliste). Dort gehört
  /// das Mausrad dem Scrollen, nicht dem Kartenzoom.
  bool _overPanel = false;

  void _setOverPanel(bool value) {
    if (_overPanel == value) return;
    setState(() => _overPanel = value);
  }

  /// Zeiger liegt über einem Detail-Blatt: dort scrollt das Mausrad das
  /// Blatt, statt die Karte zu zoomen.
  bool _overDetailPanel = false;

  void _onDetailPanelHovered() {
    final over = detailPanelHovered.value;
    if (over == _overDetailPanel || !mounted) return;
    setState(() => _overDetailPanel = over);
  }

  /// Höhe des offenen Detail-Blatts; `null` solange keines offen ist.
  double? _detailPanelHeight;

  void _onDetailPanelHeight() {
    final height = detailPanelHeight.value;
    if (height == _detailPanelHeight || !mounted) return;
    setState(() => _detailPanelHeight = height);
  }

  final _searchField = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _debounce;
  List<SearchResult> _results = const [];
  int? _selectedResult;

  /// Trefferliste eingeklappt, solange die Details eines Treffers offen waren.
  bool _resultsCollapsed = false;
  String? _scopeLabel;
  bool _withinViewport = false;
  bool _searching = false;
  bool _searchFailed = false;

  /// Ausgewählter Kategorie-Filter (Photon `osm_tag`), null = alle.
  String? _tag;

  static const _categories = <_Category>[
    _Category('pharmacy', 'amenity:pharmacy'),
    _Category('cafe', 'amenity:cafe'),
    _Category('restaurant', 'amenity:restaurant'),
    _Category('bakery', 'shop:bakery'),
    _Category('supermarket', 'shop:supermarket'),
    _Category('fuel', 'amenity:fuel'),
  ];

  /// Nachladen: angeforderte Menge (Photon max. 50), gelieferte Menge, Stand.
  int _searchLimit = 10;
  int _remoteCount = 0;
  bool _loadingMore = false;

  /// Bewertungs-Kurzfassung je Geo-URI; `null` heißt: keine Bewertungen.
  final Map<String, ReviewSummary?> _summaries = {};
  int _summaryGeneration = 0;

  /// Bewertungspunkte im Kartenausschnitt, nach Subjekt zusammengefasst.
  List<MapReviewPoint> _reviewPoints = const [];
  Timer? _reviewTimer;
  int _reviewGeneration = 0;
  String? _reviewBoundsKey;
  bool _reviewPointsEnabled = true;

  late final OsmHistorySource _history =
      OsmHistorySource(services: _state.services);
  final Map<String, OsmPlaceHistory?> _reviewHistory = {};
  final Set<String> _historyResolved = {};
  bool _resolvingHistory = false;

  /// Ab hier werden Bewertungen für Karte und Suche geladen. Das ist bewusst
  /// früher als die Anzeige: Wer über Hannover nach einem Ort sucht, soll ihn
  /// auch finden, ohne vorher bis zur POI-Ebene zu zoomen.
  static const _reviewLoadZoom = 12.0;

  /// Erst ab Zoom 17 werden die Punkte gezeichnet und gegen OSM geprüft.
  /// Vorher zeichnet der Liberty-Stil die kleinen POIs (`poi_r20`) nicht; die
  /// Prüfung fände sie nicht und der Zusatzpunkt erschiene trotz POI.
  static const _reviewDisplayZoom = 17.0;

  AppState get _state => widget.state;

  @override
  void initState() {
    super.initState();
    _appliedStyle = _state.profile.style;
    _state.addListener(_onStateChanged);
    _reviewPointsEnabled = _state.showReviewPoints;
    openDetailPoint.addListener(_syncDetailPoint);
    detailPanelHovered.addListener(_onDetailPanelHovered);
    detailPanelHeight.addListener(_onDetailPanelHeight);
    _watchStyleLoad();
    _startLocation(askPermission: false);
    _removeContextGestures = installContextGestures(
      // Auch ohne Blatt: solange eine Route über der Karte liegt, gehören
      // Rechtsklick und Langdruck der Oberfläche darüber.
      isActive: () => _styleReady && !_modalOpen && !routesAboveMap.value,
      onPoint: _onContextPoint,
      isOverPanel: isPointOverDetailPanel,
    );
    // Prüfpunkt: ?places=1 öffnet „Meine Orte" direkt, etwa zum Testen der
    // Ordner ohne Klick auf der Karte.
    if (Uri.base.queryParameters['places'] == '1') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showPlaces();
      });
    }
    // Prüfpunkt: ?settings=1 öffnet die externen Dienste, ohne Klickweg.
    if (Uri.base.queryParameters['settings'] == '1') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showSettings(start: SettingsStart.services);
      });
    }
  }

  /// Rechtsklick (Desktop) oder langes Drücken (Touch) auf der Karte:
  /// an dieser Stelle einen Ort anlegen, auch ohne vorhandenen POI.
  Future<void> _onContextPoint(double screenX, double screenY) async {
    final controller = _controller;
    if (controller == null) return;
    final box = _mapKey.currentContext?.findRenderObject() as RenderBox?;
    final origin = box?.localToGlobal(Offset.zero) ?? Offset.zero;
    try {
      final point = await controller.toLatLng(
        Point(screenX - origin.dx, screenY - origin.dy),
      );
      if (!mounted) return;
      await _openEditorAt(GeoPoint(point.latitude, point.longitude));
    } catch (error) {
      debugPrint('Kontextpunkt: $error');
    }
  }

  Future<void> _openEditorAt(GeoPoint point) => _modal(
        showPlaceEditor(context: context, state: _state, point: point),
      );

  /// Solange ein Blatt offen ist, gehören Rechtsklick und Langdruck dem Blatt.
  Future<T?> _modal<T>(Future<T?> future) async {
    _modalOpen = true;
    if (mounted) setState(() {});
    try {
      return await future;
    } finally {
      _modalOpen = false;
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    _styleTimer?.cancel();
    _removeContextGestures?.call();
    _state.removeListener(_onStateChanged);
    openDetailPoint.removeListener(_syncDetailPoint);
    detailPanelHovered.removeListener(_onDetailPanelHovered);
    detailPanelHeight.removeListener(_onDetailPanelHeight);
    _positionSub?.cancel();
    _debounce?.cancel();
    _reviewTimer?.cancel();
    _searchField.dispose();
    _searchFocus.dispose();
    _cameraMoving.dispose();
    super.dispose();
  }

  /// Meldet sich, wenn der Stil in [styleLoadTimeout] nicht angekommen ist.
  /// Ohne das bleibt die App bei fehlender Verbindung im Ladekreis stehen.
  void _watchStyleLoad() {
    _styleTimer?.cancel();
    _styleTimer = Timer(styleLoadTimeout, () {
      if (!mounted || _styleReady) return;
      setState(() => _styleSlow = true);
    });
  }

  void _reloadStyle() {
    setState(() {
      _pendingCamera = _controller?.cameraPosition;
      _styleReady = false;
      _styleSlow = false;
      _mapAttempt++;
    });
    _watchStyleLoad();
  }

  /// Startposition der Karte. Nach einem Stilwechsel die vorherige Kamera,
  /// beim ersten Aufbau Hannover.
  CameraPosition _initialCamera() {
    final camera = _pendingCamera;
    if (camera == null) {
      return const CameraPosition(
        target: LatLng(52.3759, 9.7320),
        zoom: 15,
      );
    }
    return CameraPosition(
      target: camera.target,
      zoom: camera.zoom,
      bearing: camera.bearing,
      tilt: camera.tilt,
    );
  }

  Future<void> _startLocation({required bool askPermission}) async {
    if (!askPermission) {
      final granted = await locationAlreadyGranted();
      if (!granted) return;
    }
    // Nach dem Warten kann das Blatt schon zu sein; dann darf kein Abo
    // entstehen, das niemand mehr abbestellt.
    if (!mounted) return;
    try {
      _positionSub ??= _tracker.watch().listen(
        (position) {
          _position = position;
          _syncPosition();
        },
        onError: (Object error) {
          if (!mounted) return;
          setState(() => _locationDenied = true);
          debugPrint('Standort: $error');
        },
      );
    } catch (error) {
      debugPrint('Standort: $error');
    }
  }

  void _onStateChanged() {
    if (!mounted) return;
    if (_appliedStyle != _state.profile.style) {
      // Ein anderer Kartenstil in den Einstellungen: MapLibre tauscht den Stil
      // nicht im laufenden Betrieb, deshalb neu aufbauen – an derselben Stelle.
      _appliedStyle = _state.profile.style;
      _pendingCamera = _controller?.cameraPosition;
      _poiLayers = const [];
      _styleReady = false;
      _styleSlow = false;
      _mapAttempt++;
      _watchStyleLoad();
      setState(() {});
    }
    _syncPlaces();
    // Ein eigener Ort, der gerade gespeichert wurde, steht auch in der
    // Trefferliste; ohne das behielte er dort sein altes Aussehen.
    _syncResults();
    if (_state.showReviewPoints != _reviewPointsEnabled) {
      _reviewPointsEnabled = _state.showReviewPoints;
      if (_reviewPointsEnabled) {
        _scheduleReviewPoints();
      } else {
        unawaited(_clearReviewPoints());
      }
    }
  }

  void _orientNorth() {
    // Nach einer Drehgeste ist sonst unklar, wo Norden liegt.
    _controller?.easeCamera(
      CameraUpdate.bearingTo(0),
      duration: const Duration(milliseconds: 300),
    );
  }

  void _onCameraIdle() {
    _cameraMoving.value = false;
    _syncPlaces();
    _scheduleReviewPoints();
    unawaited(_resolveReviewHistory());
  }

  /// Rückfall für die Suche, solange sich der sichtbare Kartenausschnitt
  /// nicht lesen lässt: Kartenmitte, sonst der Standardausschnitt. Der eigene
  /// Standort hat keinen Vorrang mehr, der sichtbare Ausschnitt gilt.
  GeoPoint _center() {
    final camera = _controller?.cameraPosition;
    if (camera != null) {
      return GeoPoint(camera.target.latitude, camera.target.longitude);
    }
    return const GeoPoint(52.3759, 9.7320);
  }

  Future<void> _onStyleLoaded() async {
    _styleTimer?.cancel();
    _styleSlow = false;
    final controller = _controller;
    if (controller == null) return;
    try {
      final ids = await controller.getLayerIds();
      _poiLayers = ids
          .whereType<String>()
          .where((id) => id.startsWith('poi'))
          .toList(growable: false);
    } catch (error) {
      debugPrint('POI-Layer nicht lesbar: $error');
    }

    // Die OpenFreeMap-Stile liefern Hausnummern im Vektor-Layer
    // `housenumber`, zeichnen ihn aber nicht. Ab Zoom 17 selbst beschriften;
    // MapLibre blendet aus, was sich überlagert. Ein eigener Stil ohne diesen
    // Layer lässt den Versuch scheitern, die Karte bleibt dann wie bisher.
    try {
      await controller.addSymbolLayer(
        'openmaptiles',
        'house-number-label',
        SymbolLayerProperties(
          textField: ['get', 'housenumber'],
          textFont: const ['Noto Sans Regular'],
          textSize: [
            'interpolate',
            ['linear'],
            ['zoom'],
            17,
            9,
            19,
            12,
          ],
          textColor: '#4b5563',
          textHaloColor: '#ffffff',
          textHaloWidth: 1.4,
          textMaxWidth: 6,
          textPadding: 2,
          textOptional: true,
        ),
        sourceLayer: 'housenumber',
        minzoom: 17,
        enableInteraction: false,
      );
    } catch (error) {
      debugPrint('Hausnummern-Layer: $error');
    }

    try {
      await controller.addGeoJsonSource(_placesSource, _emptyCollection);
      await controller.addCircleLayer(
        _placesSource,
        _placesLayer,
        CircleLayerProperties(
          circleRadius: ['interpolate', ['linear'], ['zoom'], 10, 5, 16, 8],
          circleColor: ['get', 'color'],
          circleStrokeColor: '#111827',
          circleStrokeWidth: 1.6,
        ),
        // Wir treffen selbst per queryRenderedFeatures; interaktive Layer
        // würden den Klick an onFeatureTapped umleiten statt an onMapClick.
        enableInteraction: false,
      );
      await controller.addSymbolLayer(
        _placesSource,
        'my-places-label',
        SymbolLayerProperties(
          textField: ['get', 'name'],
          textFont: const ['Noto Sans Regular'],
          textSize: 11,
          textColor: '#111827',
          textHaloColor: '#ffffff',
          textHaloWidth: 1.4,
          textOffset: const [0, 1.2],
          textAnchor: 'top',
          textMaxWidth: 8,
          textOptional: true,
        ),
        enableInteraction: false,
      );
    } catch (error) {
      debugPrint('Eigene-Orte-Layer: $error');
    }

    try {
      await controller.addGeoJsonSource(_resultsSource, _emptyCollection);
      await controller.addCircleLayer(
        _resultsSource,
        'search-results-circle',
        CircleLayerProperties(
          circleRadius: [
            'case',
            ['==', ['get', 'selected'], 1],
            11,
            8,
          ],
          // Violett, damit die Treffer nicht mit dem blauen Standortpunkt
          // verwechselt werden; eigene Orte amber, die Auswahl dunkel.
          circleColor: [
            'case',
            ['==', ['get', 'selected'], 1],
            '#111827',
            ['==', ['get', 'own'], 1],
            '#f59e0b',
            '#7c3aed',
          ],
          circleStrokeColor: '#ffffff',
          circleStrokeWidth: 2,
        ),
        enableInteraction: false,
      );
    } catch (error) {
      debugPrint('Such-Layer: $error');
    }

    try {
      await controller.addGeoJsonSource(_positionSource, _emptyCollection);
      await controller.addCircleLayer(
        _positionSource,
        'my-position-halo',
        CircleLayerProperties(
          circleRadius: 18,
          circleColor: '#2563eb',
          circleOpacity: 0.15,
        ),
        enableInteraction: false,
      );
      await controller.addCircleLayer(
        _positionSource,
        'my-position-dot',
        CircleLayerProperties(
          circleRadius: 7,
          circleColor: '#2563eb',
          circleStrokeColor: '#ffffff',
          circleStrokeWidth: 2.5,
        ),
        enableInteraction: false,
      );
    } catch (error) {
      debugPrint('Standort-Layer: $error');
    }

    try {
      await controller.addGeoJsonSource(_detailSource, _emptyCollection);
      await controller.addCircleLayer(
        _detailSource,
        'detail-point-circle',
        CircleLayerProperties(
          // Rot mit weißem Ring: gehört zum offenen Blatt, nicht zu den
          // amberfarbenen eigenen Orten oder den violetten Treffern.
          circleRadius: 11,
          circleColor: '#ef4444',
          circleStrokeColor: '#ffffff',
          circleStrokeWidth: 2.5,
        ),
        enableInteraction: false,
      );
    } catch (error) {
      debugPrint('Detail-Punkt-Layer: $error');
    }

    try {
      await controller.addGeoJsonSource(_reviewsSource, _emptyCollection);
      await controller.addCircleLayer(
        _reviewsSource,
        _reviewsLayer,
        CircleLayerProperties(
          // Kleiner, gedämpfter Punkt: eine Bewertung, kein OSM-POI. Bewusst
          // ruhiger als die violetten Treffer, amberfarbenen eigenen Orte und
          // der rote Punkt des offenen Blattes.
          circleRadius: [
            'case',
            ['==', ['get', 'closed'], 1],
            13,
            ['interpolate', ['linear'], ['zoom'], 12, 4, 16, 6],
          ],
          // Geschlossene Punkte liegen oft genau auf dem heutigen Nachfolger.
          // Deshalb nur ein dünner Ring statt einer gefüllten Fläche – der
          // OSM-POI darunter bleibt sichtbar.
          circleColor: [
            'case',
            ['==', ['get', 'closed'], 1],
            'rgba(0,0,0,0)',
            ['get', 'color'],
          ],
          circleStrokeColor: [
            'case',
            ['==', ['get', 'closed'], 1],
            '#6b7280',
            '#ffffff',
          ],
          circleStrokeWidth: [
            'case',
            ['==', ['get', 'closed'], 1],
            1.6,
            1.2,
          ],
          circleOpacity: 0.72,
        ),
        // Sobald OSM denselben Namen am selben Ort kennt, genügt der POI dort;
        // ein zweiter Marker wäre nur eine Dublette.
        filter: ['!=', ['get', 'matched'], 1],
        minzoom: _reviewDisplayZoom,
        enableInteraction: false,
      );
      await controller.addSymbolLayer(
        _reviewsSource,
        _reviewsStar,
        SymbolLayerProperties(
          textField: [
            'case',
            ['==', ['get', 'closed'], 1],
            '',
            '*',
          ],
          textFont: const ['Noto Sans Regular'],
          textSize: [
            'interpolate',
            ['linear'],
            ['zoom'],
            12,
            7,
            16,
            9,
          ],
          textColor: '#ffffff',
          textAllowOverlap: true,
          textIgnorePlacement: true,
        ),
        filter: ['!=', ['get', 'matched'], 1],
        minzoom: _reviewDisplayZoom,
        enableInteraction: false,
      );
      await controller.addSymbolLayer(
        _reviewsSource,
        _reviewsLabel,
        SymbolLayerProperties(
          textField: ['get', 'name'],
          textFont: const ['Noto Sans Regular'],
          textSize: [
            'interpolate',
            ['linear'],
            ['zoom'],
            17,
            0,
            18,
            10,
          ],
          textColor: [
            'case',
            ['==', ['get', 'closed'], 1],
            '#6b7280',
            '#0f766e',
          ],
          textHaloColor: '#ffffff',
          textHaloWidth: 1.4,
          textOffset: const [0, 1.1],
          textAnchor: 'top',
          textMaxWidth: 9,
          textOptional: true,
        ),
        filter: ['!=', ['get', 'matched'], 1],
        minzoom: _reviewDisplayZoom,
        enableInteraction: false,
      );
    } catch (error) {
      debugPrint('Bewertungspunkte-Layer: $error');
    }

    _styleReady = true;
    if (mounted) setState(() {});
    await _syncPlaces();
    await _syncResults();
    await _syncPosition();
    await _syncDetailPoint();
    _scheduleReviewPoints();
    // Nach dem ersten Frame noch einmal: der Quell-Upload kann sonst
    // vereinzelt vor der Style-Verarbeitung landen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncPlaces();
      _syncResults();
      _syncPosition();
      _syncDetailPoint();
      _scheduleReviewPoints();
      _maybeRunInitialQuery();
    });
  }

  static const _emptyCollection = <String, dynamic>{
    'type': 'FeatureCollection',
    'features': <dynamic>[],
  };

  /// Schreibt eine FeatureCollection in eine Quelle. Der einzige Ort, der
  /// `setGeoJsonSource` ruft: ein Fehler wird protokolliert, statt in vier
  /// Aufrufern unterschiedlich behandelt zu werden.
  Future<void> _setSource(
    String source,
    List<Map<String, dynamic>> features, {
    required String what,
  }) async {
    final controller = _controller;
    if (controller == null || !_styleReady) return;
    try {
      await controller.setGeoJsonSource(source, {
        'type': 'FeatureCollection',
        'features': features,
      });
    } catch (error) {
      debugPrint('$what aktualisieren: $error');
    }
  }

  Future<void> _syncPlaces() {
    final enabled = _state.enabledFolderKeys;
    final features = <Map<String, dynamic>>[];
    final shown = <({String name, GeoPoint point})>[];
    for (final place in _state.active) {
      final published = _state.isPublished(place);
      if (!placeShownOnMap(place, enabled, isPublished: published)) continue;
      final folder = folderKeyForPlace(
        place,
        enabled,
        isPublished: published,
      );
      // Farbe hier ausrechnen statt in der Kartenexpression: der Stil setzt sie
      // dann nur noch als `get`, unabhängig davon, wie gut die Engine
      // verschachtelte Ausdrücke versteht.
      final color = folder != null
          ? folderColorHex(folder, sort: _listSort(folder))
          : '#ffffff';
      features.add(<String, dynamic>{
        'type': 'Feature',
        'id': place.id,
        'geometry': {
          'type': 'Point',
          'coordinates': [place.lon, place.lat],
        },
        'properties': {
          'id': place.id,
          'name': place.name,
          'color': color,
        },
      });
      shown.add((name: place.name, point: GeoPoint(place.lat, place.lon)));
    }
    // Veröffentlichte Bewertungen ohne eigenen Ort liegen nur hier, nicht in
    // der Mangrove-Ebene: sonst hinge der Ordner an Zoom und Netz.
    if (_state.isFolderPointsEnabled(publishedFolderKey)) {
      final color = folderColorHex(publishedFolderKey);
      for (final review in _state.publishedReviews) {
        final geo = GeoUri.tryParse(review.subject);
        if (geo == null) continue;
        final query = (geo.query ?? '').trim();
        final name = query.isEmpty
            ? '${geo.lat.toStringAsFixed(5)}, ${geo.lon.toStringAsFixed(5)}'
            : query;
        final point = GeoPoint(geo.lat, geo.lon);
        final normalized = normalizeSearchText(name);
        final duplicate = shown.any(
          (place) =>
              normalizeSearchText(place.name) == normalized &&
              distanceMeters(place.point, point) < 50,
        );
        if (duplicate) continue;
        final id = 'published:${review.signature}';
        features.add(<String, dynamic>{
          'type': 'Feature',
          'id': id,
          'geometry': {
            'type': 'Point',
            'coordinates': [point.lon, point.lat],
          },
          'properties': {
            'id': id,
            'publishedId': review.signature,
            'name': name,
            'color': color,
          },
        });
        shown.add((name: name, point: point));
      }
    }
    return _setSource(_placesSource, features, what: 'Orte');
  }

  /// Der Sortierwert einer eigenen Liste; automatische Ordner haben keinen.
  int _listSort(String key) {
    for (final list in _state.lists) {
      if (list.id == key) return list.sort;
    }
    return 1;
  }

  /// Fährt zu den Punkten eines Ordners, wenn er eingeschaltet wird. Sonst
  /// bleibt der Schalter wirkungslos, wenn die Orte außerhalb des Ausschnitts
  /// liegen.
  void _focusFolder(String key) {
    final points = <GeoPoint>[];
    switch (key) {
      case savedFolderKey:
        points.addAll(_pointsOfPlaces(_state.saved));
      case visitedFolderKey:
        points.addAll(_pointsOfPlaces(_state.visited));
      case privateFolderKey:
        points.addAll(_pointsOfPlaces(_state.privateRatingPlaces));
      case publishedFolderKey:
        for (final review in _state.publishedReviews) {
          final geo = GeoUri.tryParse(review.subject);
          if (geo != null) points.add(GeoPoint(geo.lat, geo.lon));
        }
      default:
        points.addAll(_pointsOfPlaces(_state.inList(key)));
    }
    if (points.isEmpty) return;
    final controller = _controller;
    if (controller == null) return;
    var south = points.first.lat;
    var north = points.first.lat;
    var west = points.first.lon;
    var east = points.first.lon;
    for (final point in points.skip(1)) {
      south = point.lat < south ? point.lat : south;
      north = point.lat > north ? point.lat : north;
      west = point.lon < west ? point.lon : west;
      east = point.lon > east ? point.lon : east;
    }
    // Ein einzelner Punkt hat keine Ausdehnung; ein kleiner Rahmen hält den
    // Zoom vernünftig und lässt Platz für das Blatt.
    if (south == north) {
      south -= 0.002;
      north += 0.002;
    }
    if (west == east) {
      west -= 0.002;
      east += 0.002;
    }
    controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(south, west),
          northeast: LatLng(north, east),
        ),
        left: 64,
        top: 64,
        right: 64,
        // Das Blatt liegt über der unteren Kartenhälfte; sonst lägen die
        // Punkte genau darunter.
        bottom: MediaQuery.sizeOf(context).height * 0.55,
      ),
      duration: const Duration(milliseconds: 600),
    );
  }

  List<GeoPoint> _pointsOfPlaces(Iterable<Place> places) => [
        for (final place in places) GeoPoint(place.lat, place.lon),
      ];

  Future<void> _syncResults() {
    final features = <Map<String, dynamic>>[];
    for (var i = 0; i < _results.length; i++) {
      final result = _results[i];
      features.add(<String, dynamic>{
        'type': 'Feature',
        'geometry': {
          'type': 'Point',
          'coordinates': [result.point.lon, result.point.lat],
        },
        'properties': {
          'name': result.label,
          'index': i,
          'own': result.placeId == null ? 0 : 1,
          'selected': i == _selectedResult ? 1 : 0,
        },
      });
    }
    return _setSource(_resultsSource, features, what: 'Treffer');
  }

  /// Roter Punkt am gerade geöffneten Ort/POI; verschwindet mit dem Blatt.
  Future<void> _syncDetailPoint() {
    final point = openDetailPoint.value;
    return _setSource(
      _detailSource,
      point == null
          ? const []
          : [
              <String, dynamic>{
                'type': 'Feature',
                'geometry': {
                  'type': 'Point',
                  'coordinates': [point.lon, point.lat],
                },
                'properties': {'kind': 'open-detail'},
              },
            ],
      what: 'Detail-Punkt',
    );
  }

  /// Nach dem Bewegen kurz warten: beim Ziehen kommen viele `idle`-Ereignisse,
  /// und jede Anfrage an Mangrove soll nur den stehengebliebenen Ausschnitt
  /// treffen.
  void _scheduleReviewPoints({bool force = false}) {
    _reviewTimer?.cancel();
    _reviewTimer = Timer(const Duration(milliseconds: 600), () {
      unawaited(_refreshReviewPoints(force: force));
    });
  }

  Future<void> _clearReviewPoints() async {
    _reviewTimer?.cancel();
    _reviewGeneration++;
    _reviewBoundsKey = null;
    _reviewPoints = const [];
    await _syncReviewPoints();
  }

  /// Holt Bewertungen im sichtbaren Ausschnitt und macht daraus einen Punkt je
  /// Subjekt. Diese Punkte sind absichtlich von OSM-POIs getrennt: sie können
  /// ein Geschäft zeigen, das OSM nicht mehr kennt (oder nie kannte).
  Future<void> _refreshReviewPoints({bool force = false}) async {
    final controller = _controller;
    if (!_styleReady || controller == null) return;

    if (!_state.showReviewPoints) {
      await _clearReviewPoints();
      return;
    }
    if ((controller.cameraPosition?.zoom ?? 0) < _reviewLoadZoom) {
      await _clearReviewPoints();
      return;
    }

    final generation = ++_reviewGeneration;
    try {
      final region = await controller.getVisibleRegion();
      final bounds = GeoBounds(
        region.southwest.latitude,
        region.southwest.longitude,
        region.northeast.latitude,
        region.northeast.longitude,
      );
      final zoom = (controller.cameraPosition?.zoom ?? 0).round();
      final key = [
        bounds.south.toStringAsFixed(2),
        bounds.west.toStringAsFixed(2),
        bounds.north.toStringAsFixed(2),
        bounds.east.toStringAsFixed(2),
        zoom,
      ].join(':');
      if (!force && key == _reviewBoundsKey) return;

      final reviews = await _state.reviews.inBounds(bounds);
      if (!mounted || generation != _reviewGeneration) return;

      _reviewBoundsKey = key;
      _reviewPoints = reviewPointsOf(reviews);
      await _syncReviewPoints();
      unawaited(_resolveReviewHistory());
    } catch (error) {
      // Kein Cache: ein Netzfehler soll beim nächsten Ausschnitt neu versuchen.
      debugPrint('Bewertungspunkte laden: $error');
    }
  }

  Future<void> _syncReviewPoints() {
    final showAll = _state.showReviewPoints;
    final features = <Map<String, dynamic>>[];
    for (final review in _reviewPoints) {
      // Eigene veröffentlichte Bewertungen zeichnet die Orte-Ebene, damit der
      // Ordner „Veröffentlicht" unabhängig von Zoom und Netz wirkt.
      if (_isOwnPublishedReview(review)) continue;
      if (!showAll) continue;
      features.add(<String, dynamic>{
        'type': 'Feature',
        'geometry': {
          'type': 'Point',
          'coordinates': [review.point.lon, review.point.lat],
        },
        'properties': {
          'name': review.name,
          'lat': review.point.lat,
          'lon': review.point.lon,
          'count': review.count,
          'closed': _reviewHistory[_reviewKey(review)]?.isClosed == true
              ? 1
              : 0,
          'matched': _isMatchedToPoi(review) ? 1 : 0,
          'color': '#0f766e',
        },
      });
    }
    return _setSource(_reviewsSource, features, what: 'Bewertungspunkte');
  }

  /// Ob dieser Punkt zu einer in dieser App veröffentlichten Bewertung
  /// gehört. Vergleich wie beim Zusammenfassen: Name plus Nähe.
  bool _isOwnPublishedReview(MapReviewPoint point) {
    final name = normalizeSearchText(point.name);
    if (name.isEmpty) return false;
    for (final review in _state.publishedReviews) {
      final geo = GeoUri.tryParse(review.subject);
      if (geo == null) continue;
      if (normalizeSearchText(geo.query ?? '') != name) continue;
      if (distanceMeters(GeoPoint(geo.lat, geo.lon), point.point) < 50) {
        return true;
      }
    }
    return false;
  }

  String _reviewKey(MapReviewPoint point) =>
      '${normalizeSearchText(point.name)}:'
      '${point.point.lat.toStringAsFixed(5)}:'
      '${point.point.lon.toStringAsFixed(5)}';

  /// Ob OSM an dieser Stelle denselben POI führt. Solange das nicht geprüft
  /// ist, bleibt der Zusatzpunkt unsichtbar; er soll OSM nicht doppeln.
  bool _isMatchedToPoi(MapReviewPoint point) {
    final key = _reviewKey(point);
    if (!_historyResolved.contains(key)) return true;
    final history = _reviewHistory[key];
    return history != null && !history.isClosed;
  }

  /// Prüft für jeden Bewertungspunkt, ob OSM dort noch denselben Namen kennt.
  /// Wenn der heutige POI anders heißt, liefert die OSM-Historie den Zeitpunkt
  /// der Umbenennung/Löschung – erst dann gilt der Punkt als geschlossen.
  ///
  /// Nur ab einer Zoomstufe, in der die POI-Layer wirklich gezeichnet sind;
  /// die Antworten werden je Name und Ort gemerkt.
  Future<void> _resolveReviewHistory() async {
    if (_resolvingHistory || !_state.showReviewPoints) return;
    final controller = _controller;
    if (!_styleReady ||
        controller == null ||
        _poiLayers.isEmpty ||
        _reviewPoints.isEmpty) {
      return;
    }
    if ((controller.cameraPosition?.zoom ?? 0) < _reviewDisplayZoom) return;

    _resolvingHistory = true;
    final generation = _reviewGeneration;
    var changed = false;
    try {
      for (final point in List<MapReviewPoint>.of(_reviewPoints)) {
        if (!mounted || generation != _reviewGeneration) return;
        final key = _reviewKey(point);
        if (_reviewHistory.containsKey(key)) continue;

        final features = await _poiFeaturesAt(controller, point.point);
        if (features.isEmpty) {
          // Kein gezeichneter POI an dieser Stelle: der Bewertungspunkt steht
          // für sich und bleibt sichtbar.
          _reviewHistory[key] = null;
          _historyResolved.add(key);
          changed = true;
          continue;
        }
        final wanted = normalizeSearchText(point.name);
        var sameName = false;
        int? osmId;
        for (final feature in features) {
          final name = feature['name'];
          if (name is! String || name.trim().isEmpty) continue;
          if (normalizeSearchText(name) == wanted) {
            sameName = true;
            break;
          }
          osmId ??= _intOf(feature['osm_id']);
        }
        if (sameName) {
          _reviewHistory[key] = const OsmPlaceHistory();
          _historyResolved.add(key);
          changed = true;
          continue;
        }
        if (osmId == null) {
          _reviewHistory[key] = null;
          _historyResolved.add(key);
          changed = true;
          continue;
        }

        final status = await _history.lookup(name: point.name, id: osmId);
        if (!mounted || generation != _reviewGeneration) return;
        _reviewHistory[key] = status;
        _historyResolved.add(key);
        changed = true;
      }
      if (changed && mounted && generation == _reviewGeneration) {
        // Erst hier neu schreiben: ein aktiver OSM-POI blendet den
        // zusätzlichen Bewertungspunkt aus, ein geschlossener färbt ihn grau.
        await _syncReviewPoints();
        if (mounted) setState(() {});
      }
    } catch (error) {
      debugPrint('OSM-Historie der Bewertungspunkte: $error');
    } finally {
      _resolvingHistory = false;
    }
  }

  /// Die gezeichneten POIs an einem Punkt. Ein wenig um den Punkt herum, weil
  /// Symbol und Anker nicht exakt auf der Koordinate liegen.
  Future<List<Map<String, dynamic>>> _poiFeaturesAt(
    MapLibreMapController controller,
    GeoPoint point,
  ) async {
    final out = <Map<String, dynamic>>[];
    final screen = await controller.toScreenLocation(
      LatLng(point.lat, point.lon),
    );
    for (final offset in const [
      Offset.zero,
      Offset(12, 0),
      Offset(-12, 0),
      Offset(0, 12),
      Offset(0, -12),
      Offset(20, 20),
      Offset(-20, 20),
      Offset(20, -20),
      Offset(-20, -20),
    ]) {
      final hits = await controller.queryRenderedFeatures(
        Point(screen.x + offset.dx, screen.y + offset.dy),
        _poiLayers,
        null,
      );
      for (final hit in hits) {
        final props = _propertiesOf(hit);
        if (props['name'] is String) out.add(props);
      }
    }
    return out;
  }

  Future<void> _syncPosition() {
    final position = _position;
    return _setSource(
      _positionSource,
      position == null
          ? const []
          : [
              <String, dynamic>{
                'type': 'Feature',
                'geometry': {
                  'type': 'Point',
                  'coordinates': [position.lon, position.lat],
                },
                'properties': {'kind': 'position'},
              },
            ],
      what: 'Standort',
    );
  }

  Future<void> _onMapClick(Point<double> point, LatLng coordinates) async {
    final controller = _controller;
    if (controller == null || !_styleReady) return;

    try {
      final found = await controller.queryRenderedFeatures(
        point,
        const ['search-results-circle'],
        null,
      );
      if (found.isNotEmpty) {
        final index = _intOf(_propertiesOf(found.first)['index']);
        if (index != null && index >= 0 && index < _results.length) {
          await _openResultAt(index);
          return;
        }
      }
    } catch (error) {
      debugPrint('Treffer treffen: $error');
    }

    try {
      final own = await controller.queryRenderedFeatures(
        point,
        const [_placesLayer],
        null,
      );
      if (own.isNotEmpty) {
        final props = _propertiesOf(own.first);
        final publishedId = props['publishedId'];
        if (publishedId is String) {
          for (final review in _state.publishedReviews) {
            if (review.signature != publishedId) continue;
            final geo = GeoUri.tryParse(review.subject);
            if (geo != null) {
              await showPoiDetails(
                context: context,
                state: _state,
                point: GeoPoint(geo.lat, geo.lon),
                name: (geo.query ?? '').trim(),
                categoryId: 'other',
                cameraMoving: _cameraMoving,
                overlay: _detailOverlayState,
              );
              return;
            }
            break;
          }
        }
        final id = props['id'];
        if (id is String) {
          await showPlaceDetails(
            context: context,
            state: _state,
            placeId: id,
            cameraMoving: _cameraMoving,
            overlay: _detailOverlayState,
          );
          return;
        }
      }
    } catch (error) {
      debugPrint('Orte treffen: $error');
    }

    try {
      final reviews = await controller.queryRenderedFeatures(
        point,
        const [_reviewsLayer],
        null,
      );
      if (reviews.isNotEmpty) {
        final props = _propertiesOf(reviews.first);
        final name = (props['name'] as String?)?.trim();
        final lat = (props['lat'] as num?)?.toDouble();
        final lon = (props['lon'] as num?)?.toDouble();
        // Ein geschlossener Punkt ist nur ein Ring um den heutigen POI. Der
        // Klick gehört dann dem POI; die alte Bewertung steht in der Suche.
        final closed = _intOf(props['closed']) == 1;
        if (!closed &&
            name != null &&
            name.isNotEmpty &&
            lat != null &&
            lon != null) {
          await showPoiDetails(
            context: context,
            state: _state,
            point: GeoPoint(lat, lon),
            name: name,
            categoryId: 'other',
            cameraMoving: _cameraMoving,
            overlay: _detailOverlayState,
          );
          return;
        }
      }
    } catch (error) {
      debugPrint('Bewertungspunkt treffen: $error');
    }

    if (_poiLayers.isEmpty) return;
    try {
      final hits = await controller.queryRenderedFeatures(
        point,
        _poiLayers,
        null,
      );
      for (final hit in hits) {
        final props = _propertiesOf(hit);
        final name = (props['name'] as String?)?.trim();
        if (name == null || name.isEmpty) continue;
        final tapPoint = _pointOf(hit) ??
            GeoPoint(coordinates.latitude, coordinates.longitude);
        final osmId = props['osm_id'];
        await showPoiDetails(
          context: context,
          state: _state,
          point: tapPoint,
          name: name,
          categoryId: categoryFromOsm(
            props['class'] as String?,
            props['subclass'] as String?,
          ),
          sourceRef: osmId == null ? null : 'osm:$osmId',
          cameraMoving: _cameraMoving,
          overlay: _detailOverlayState,
        );
        return;
      }
    } catch (error) {
      debugPrint('POI treffen: $error');
    }

    // Hausnummern sind nur Beschriftung, kein POI: die Adresse kommt aus der
    // Rückwärtsauflösung, damit das Blatt den Ort vollständig zeigt.
    try {
      final house = await controller.queryRenderedFeatures(
        point,
        const ['house-number-label'],
        null,
      );
      if (house.isNotEmpty) {
        final props = _propertiesOf(house.first);
        final number = (props['housenumber'] as String?)?.trim();
        final tapPoint = _pointOf(house.first) ??
            GeoPoint(coordinates.latitude, coordinates.longitude);
        PoiDetails? details;
        try {
          details = await _state.details.forPoi(point: tapPoint);
        } catch (_) {
          // Ohne Antwort bleibt die Nummer selbst als Titel.
        }
        if (!mounted) return;
        final l10n = AppLocalizations.of(context);
        final address = details?.addressLine;
        final name = (address != null && address.trim().isNotEmpty)
            ? address
            : (number != null && number.isNotEmpty)
                ? l10n.houseNumberFallback(number)
                : l10n.placeFallback;
        await showPoiDetails(
          context: context,
          state: _state,
          point: tapPoint,
          name: name,
          categoryId: 'other',
          sourceRef: details?.osmRef,
          isAddress: true,
          addressLine: address,
          cameraMoving: _cameraMoving,
          overlay: _detailOverlayState,
        );
        return;
      }
    } catch (error) {
      debugPrint('Hausnummer treffen: $error');
    }
  }

  Map<String, dynamic> _propertiesOf(dynamic feature) {
    if (feature is! Map) return const {};
    final props = feature['properties'];
    if (props is! Map) return const {};
    return props.map((key, value) => MapEntry('$key', value));
  }

  int? _intOf(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  GeoPoint? _pointOf(dynamic feature) {
    if (feature is! Map) return null;
    final geometry = feature['geometry'];
    if (geometry is! Map || geometry['type'] != 'Point') return null;
    final coordinates = geometry['coordinates'];
    if (coordinates is! List || coordinates.length < 2) return null;
    final lon = coordinates[0];
    final lat = coordinates[1];
    if (lon is! num || lat is! num) return null;
    return GeoPoint(lat.toDouble(), lon.toDouble());
  }

  Future<void> _locate() async {
    final controller = _controller;
    if (controller == null) return;

    // Sofort springen, wo wir schon etwas wissen: aus dem laufenden Strom,
    // sonst aus der zuletzt gemerkten Position des Systems. Erst der echte Fix
    // verfeinert danach – auf ihn zu warten kostet gut eine Sekunde.
    var position = _position;
    position ??= await _tracker.lastKnown();
    if (!mounted) return;

    if (position != null) {
      _locationDenied = false;
      _position = position;
      _syncPosition();
      // Stream anwerfen und Fix nachziehen, aber den Kartenflug nicht darauf
      // warten lassen.
      unawaited(_startLocation(askPermission: true));
      unawaited(_refineLocation(controller, from: position));
      await controller.easeCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(position.lat, position.lon),
          16,
        ),
        duration: const Duration(milliseconds: 600),
      );
      return;
    }

    // Gar nichts bekannt: hier bleibt nur der frische Fix.
    try {
      final fresh = await _tracker.current();
      if (!mounted) return;
      _position = fresh;
      _locationDenied = false;
      _syncPosition();
      unawaited(_startLocation(askPermission: true));
      await controller.easeCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(fresh.lat, fresh.lon),
          16,
        ),
        duration: const Duration(milliseconds: 600),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _locationDenied = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).locationUnavailable),
        ),
      );
    }
  }

  /// Verfeinert den Sprung auf eine gemerkte oder alte Position: den echten
  /// Fix holen, den Punkt nachziehen und die Karte nachführen – aber nur,
  /// solange der Nutzer inzwischen nicht selbst weggeschoben hat.
  Future<void> _refineLocation(
    MapLibreMapController controller, {
    required GeoPoint from,
  }) async {
    final GeoPoint fresh;
    try {
      fresh = await _tracker.current();
    } catch (_) {
      // Der grobe Sprung steht schon; für den Feinschliff kein Fehlerdialog.
      return;
    }
    if (!mounted) return;
    _position = fresh;
    _locationDenied = false;
    _syncPosition();

    final target = controller.cameraPosition?.target;
    if (target == null) return;
    final moved = distanceMeters(from, GeoPoint(target.latitude, target.longitude));
    if (moved > 300) return;
    await controller.easeCamera(
      CameraUpdate.newLatLng(LatLng(fresh.lat, fresh.lon)),
      duration: const Duration(milliseconds: 400),
    );
  }

  void _onSearchChanged(String value) {
    // Chip-Reihe erscheint erst ab zwei Zeichen.
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _runSearch);
  }

  Future<void> _runSearch({bool more = false}) async {
    final query = _searchField.text.trim();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    if (query.length < 2) {
      _resetResults();
      await _syncResults();
      return;
    }

    if (more) {
      if (_loadingMore || !_canLoadMore) return;
      _searchLimit = (_searchLimit + 10).clamp(10, 50);
      setState(() => _loadingMore = true);
    } else {
      _searchLimit = 10;
      _summaryGeneration++;
      _summaries.clear();
      // Neue Suche: das offene Detail-Blatt klappt auf seine Kopfzeile
      // zusammen, damit die Trefferliste den Blick bekommt.
      collapseOpenDetailPanel();
      setState(() {
        _searching = true;
        _searchFailed = false;
        _selectedResult = null;
        _resultsCollapsed = false;
      });
    }

    // Bezugspunkt der Umgebungssuche und Grenze für „im Kartenbereich" sind
    // der sichtbare Ausschnitt: die Trefferliste verdeckt den oberen Teil
    // der Karte, der ist nicht zu sehen.
    final area = await _visibleSearchArea();
    final center = area?.center ?? _center();
    final within = _withinViewport ? area?.bounds : null;
    final own = _ownResults(query, center, within);
    // Kategorie-Chips haben Vorrang; sonst darf auch der Suchtext eine
    // Kategorie treffen („Klamotten" → Kleidung).
    final categoryMatches = _tag == null
        ? matchCategories(
            query,
            label: (id) => categoryName(l10n, id),
          )
        : const <PlaceCategory>[];
    final category =
        categoryMatches.isEmpty ? null : categoryMatches.first;
    // Eine Kategoriesuche meint POIs dieser Kategorie; ein Bewertungspunkt
    // ohne POI hat keine Kategorie und gehört dann nicht in die Liste.
    var review = category == null
        ? _reviewResults(query, center, within)
        : const <SearchResult>[];
    var categoryFallback = false;

    Future<SearchOutcome> request({required bool scoped}) async {
      if (category != null) {
        final provider = _state.categorySearch;
        if (provider != null) {
          try {
            final results = await provider.searchCategory(
              category.id,
              near: center,
              limit: _searchLimit,
              within: scoped ? within : null,
            );
            return SearchOutcome(
              results,
              scopeLabel: categoryName(l10n, category.id),
            );
          } catch (_) {
            categoryFallback = true;
            // Photon als Rückfall, damit die Suche nicht ganz ausfällt.
          }
        }
      }
      return _state.search.search(
        query,
        near: center,
        within: scoped ? within : null,
        limit: _searchLimit,
        // Fällt Overpass aus, bleibt wenigstens die Kategorie als
        // Photon-`osm_tag` erhalten. Vorher fiel sie weg und es blieb eine
        // reine Namenssuche.
        tags: _tag != null ? [_tag!] : _photonTags(category),
      );
    }

    try {
      var outcome = await request(scoped: true);
      if (!mounted) return;
      if (_searchField.text.trim() != query) {
        // Abgelöste Anfrage: den Nachlade-Knopf nicht im Ladezustand lassen.
        if (more) setState(() => _loadingMore = false);
        return;
      }

      var merged = _mergeResults(own, review, outcome.results);
      var filterDropped = false;

      // Nichts im Ausschnitt: der Filter hat sich erledigt, also ohne ihn
      // weitersuchen statt eine leere Liste zu zeigen.
      if (within != null && merged.isEmpty) {
        filterDropped = true;
        _withinViewport = false;
        outcome = await request(scoped: false);
        if (!mounted) return;
        if (_searchField.text.trim() != query) {
          if (more) setState(() => _loadingMore = false);
          return;
        }
        final ownAll = _ownResults(query, center, null);
        review = category == null
            ? _reviewResults(query, center, null)
            : const <SearchResult>[];
        merged = _mergeResults(ownAll, review, outcome.results);
      }

      setState(() {
        _results = merged;
        _remoteCount = outcome.results.length;
        _scopeLabel = filterDropped
            ? null
            : outcome.scopeLabel ??
                (within != null ? l10n.viewportScope : null);
        if (!more) _selectedResult = null;
        _searching = false;
        _loadingMore = false;
      });
      await _syncResults();

      if (filterDropped && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.filterDropped),
            duration: const Duration(seconds: 3),
          ),
        );
      } else if (categoryFallback && !more && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.categorySearchFallback),
            duration: const Duration(seconds: 3),
          ),
        );
      }

      // Eine vollständige Adresse liefert genau einen Treffer. Dann gleich die
      // Detailkarte zeigen, statt eine Liste mit einer einzigen Zeile.
      final singleAddress =
          !more && outcome.isAddress && _results.length == 1;
      if (singleAddress) {
        _selectResult(0);
      } else if (!more &&
          (within == null || filterDropped) &&
          _results.isNotEmpty) {
        // Die Treffer sollen sichtbar sein, ohne dass man nachhilft. Bei
        // „im Kartenbereich" bleibt der Ausschnitt, wie er ist; beim Nachladen
        // erst recht.
        _fitResults();
      }
      _loadSummaries();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        // Beim Nachladen bleibt die bisherige Seite stehen: ein Fehler beim
        // Weitersuchen darf die Treffer nicht wegwischen.
        if (!more) {
          _results = _mergeResults(own, review, const []);
          _remoteCount = 0;
          _scopeLabel = null;
          _searchFailed = _results.isEmpty;
        }
        _searching = false;
        _loadingMore = false;
      });
      await _syncResults();
      if (more && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.searchUnavailable),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  /// Weitere Treffer sind möglich, solange die letzte Anfrage die Grenze
  /// ausgeschöpft hat und die Quelle noch Luft hat (max. 50).
  bool get _canLoadMore => _remoteCount >= _searchLimit && _searchLimit < 50;

  /// Schlüssel für die Bewertungs-Kurzfassung: dieselbe Geo-URI, die auch
  /// Mangrove als Subjekt benutzt.
  String _summaryKey(SearchResult result) => GeoUri(
        lat: result.point.lat,
        lon: result.point.lon,
        radius: 25,
        query: result.label,
      ).build();

  /// Holt die Bewertungen nach und nach; bricht ab, wenn eine neue Suche
  /// dazwischenkommt.
  Future<void> _loadSummaries() async {
    final generation = _summaryGeneration;
    for (final result in List<SearchResult>.of(_results)) {
      final key = _summaryKey(result);
      if (_summaries.containsKey(key)) continue;
      final summary = await _state.summaries.forSubject(key);
      if (!mounted || generation != _summaryGeneration) return;
      setState(() => _summaries[key] = summary);
    }
  }

  void _resetResults() {
    _summaryGeneration++;
    _summaries.clear();
    _remoteCount = 0;
    _searchLimit = 10;
    setState(() {
      _results = const [];
      _selectedResult = null;
      _resultsCollapsed = false;
      _scopeLabel = null;
      _searching = false;
      _loadingMore = false;
      _searchFailed = false;
    });
  }

  /// Photon erwartet `amenity:pharmacy`, die Kategorientabelle schreibt
  /// `amenity=pharmacy`.
  List<String>? _photonTags(PlaceCategory? category) {
    if (category == null) return null;
    final tags = osmTagsForCategory(category.id);
    if (tags.isEmpty) return null;
    return [for (final tag in tags) tag.replaceFirst('=', ':')];
  }

  /// Eigene Orte, die zum Suchtext passen. Sie stehen vor den Netztreffern.
  List<SearchResult> _ownResults(
    String query,
    GeoPoint center,
    GeoBounds? within,
  ) {
    final l10n = AppLocalizations.of(context);
    return _state
        .localMatches(
          query,
          categoryLabel: (id) => categoryName(l10n, id),
        )
        .where((place) =>
            placeShownOnMap(
              place,
              _state.enabledFolderKeys,
              isPublished: _state.isPublished(place),
            ) &&
            (within == null ||
                within.contains(GeoPoint(place.lat, place.lon))))
        .take(5)
        .map(
          (place) => SearchResult(
            label: place.name,
            subtitle: [
              l10n.ownPlace,
              if (_state.reportFor(placeId: place.id) != null)
                l10n.proposalLabel,
              categoryName(l10n, place.categoryId),
              if ((place.note ?? '').isNotEmpty) place.note!,
            ].join(' · '),
            point: GeoPoint(place.lat, place.lon),
            categoryId: place.categoryId,
            source: 'own',
            distanceMeters:
                distanceMeters(center, GeoPoint(place.lat, place.lon)),
            placeId: place.id,
          ),
        )
        .toList();
  }

  /// Bewertungspunkte aus dem geladenen Kartenausschnitt, die zum Suchtext
  /// passen. Sie stehen zwischen eigenen Orten und Netztreffern: ein Ort, den
  /// nur noch die Bewertung kennt, soll in der Suche nicht fehlen.
  List<SearchResult> _reviewResults(
    String query,
    GeoPoint center,
    GeoBounds? within,
  ) {
    if (!_state.showReviewPoints || _reviewPoints.isEmpty) return const [];
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    var points = matchingReviewPoints(_reviewPoints, query, within: within);
    // Ein ausgeblendeter Ordner „Veröffentlicht" nimmt seine Punkte auch aus
    // der Suche.
    if (!_state.isFolderPointsEnabled(publishedFolderKey)) {
      points = points.where((point) => !_isOwnPublishedReview(point)).toList();
    }
    return points
        .map(
          (point) {
            final closedAt = _reviewHistory[_reviewKey(point)]?.closedAt;
            return SearchResult(
              label: point.name,
              subtitle: closedAt == null
                  ? l10n.reviewPointResult
                  : l10n.reviewPointClosed(
                      DateFormat.yMd(locale).format(closedAt.toLocal()),
                    ),
              point: point.point,
              categoryId: 'other',
              source: 'mangrove',
              distanceMeters: distanceMeters(center, point.point),
            );
          },
        )
        .toList();
  }

  /// Ein eigener Ort oder Bewertungspunkt verdrängt den gleichnamigen
  /// Netztreffer an derselben Stelle – sonst stünde der Ort zweimal in der
  /// Liste. Die Regeln stehen in [mergeLocalSearchResults], damit sie prüfbar
  /// bleiben.
  List<SearchResult> _mergeResults(
    List<SearchResult> own,
    List<SearchResult> review,
    List<SearchResult> remote,
  ) =>
      mergeLocalSearchResults(own: own, review: review, remote: remote);

  Future<void> _selectResult(int index) async {
    final result = _results[index];
    setState(() {
      _selectedResult = index;
      _resultsCollapsed = true;
    });
    _syncResults();
    // Karte fliegt hin, die Liste bleibt offen – der Standortpunkt bleibt
    // als eigene Ebene sichtbar. Ein Ort wird als Ganzes gezeigt, ein POI
    // aus der Nähe.
    _controller?.easeCamera(
      CameraUpdate.newLatLngZoom(
        LatLng(result.point.lat, result.point.lon),
        _zoomFor(result.kind),
      ),
      duration: const Duration(milliseconds: 500),
    );
    // Derselbe Weg wie beim Pin: Details samt Bewertungen zeigen.
    await _openResultAt(index);
  }

  /// Klick auf den Pin: Eintrag in der Liste markieren und – wie beim
  /// POI-Tap – Details samt Bewertungen zeigen.
  Future<void> _openResultAt(int index) async {
    final result = _results[index];
    setState(() {
      _selectedResult = index;
      _resultsCollapsed = true;
    });
    _syncResults();
    if (result.placeId != null) {
      await showPlaceDetails(
        context: context,
        state: _state,
        placeId: result.placeId!,
        cameraMoving: _cameraMoving,
        overlay: _detailOverlayState,
      );
      return;
    }
    await showPoiDetails(
      context: context,
      state: _state,
      point: result.point,
      name: result.label,
      categoryId: result.categoryId,
      sourceRef: result.sourceRef,
      isAddress: result.isAddress,
      cameraMoving: _cameraMoving,
      overlay: _detailOverlayState,
    );
  }

  Future<void> _saveResult(SearchResult result) async {
    final existingId = result.placeId;
    if (existingId != null) {
      await showPlaceDetails(
        context: context,
        state: _state,
        placeId: existingId,
        cameraMoving: _cameraMoving,
        overlay: _detailOverlayState,
      );
      return;
    }
    final duplicate = _state.duplicateOf(result.point, result.label);
    if (duplicate != null) {
      await showPlaceDetails(
        context: context,
        state: _state,
        placeId: duplicate.id,
        cameraMoving: _cameraMoving,
        overlay: _detailOverlayState,
      );
      return;
    }
    await _modal(
      showPlaceEditor(
        context: context,
        state: _state,
        point: result.point,
        initialName: result.label,
        initialCategory: result.categoryId,
        initialSource:
            result.source == 'photon' ? PlaceSource.photon : PlaceSource.self,
        initialSourceRef: result.sourceRef,
      ),
    );
  }

  void _clearResults() {
    _resetResults();
    if (_overPanel) setState(() => _overPanel = false);
    _syncResults();
  }

  /// Rechteck der Karte, das die Bedienfelder nicht verdecken, in
  /// Kartenpixeln. Suche, Chips und Trefferliste liegen oben darüber.
  Rect? _visibleRect() {
    final mapBox = _mapKey.currentContext?.findRenderObject() as RenderBox?;
    if (mapBox == null || !mapBox.hasSize) return null;
    final panelBox =
        _panelKey.currentContext?.findRenderObject() as RenderBox?;
    var top = 0.0;
    if (panelBox != null) {
      top = mapBox
          .globalToLocal(panelBox.localToGlobal(Offset(0, panelBox.size.height)))
          .dy;
    }
    return Rect.fromLTRB(
      0,
      top.clamp(0.0, mapBox.size.height),
      mapBox.size.width,
      mapBox.size.height,
    );
  }

  /// Mitte und Grenzen des sichtbaren Kartenausschnitts als Bezug für die
  /// Suche. Ohne lesbaren Ausschnitt bleibt es bei der Kartenmitte bzw. der
  /// Suche ohne Grenze.
  Future<({GeoPoint center, GeoBounds bounds})?> _visibleSearchArea() async {
    final controller = _controller;
    final rect = _visibleRect();
    if (controller == null || rect == null) return null;
    try {
      final corners = await Future.wait([
        controller.toLatLng(Point(rect.left, rect.top)),
        controller.toLatLng(Point(rect.right, rect.top)),
        controller.toLatLng(Point(rect.right, rect.bottom)),
        controller.toLatLng(Point(rect.left, rect.bottom)),
        controller.toLatLng(Point(rect.center.dx, rect.center.dy)),
      ]);
      final lats = [for (final corner in corners) corner.latitude];
      final lons = [for (final corner in corners) corner.longitude];
      final center = corners.last;
      return (
        center: GeoPoint(center.latitude, center.longitude),
        bounds: GeoBounds(
          lats.reduce((a, b) => a < b ? a : b),
          lons.reduce((a, b) => a < b ? a : b),
          lats.reduce((a, b) => a > b ? a : b),
          lons.reduce((a, b) => a > b ? a : b),
        ),
      );
    } catch (_) {
      return null;
    }
  }

  /// Ein Suchtreffer kann ein Punkt (Haus, Laden) oder ein ganzer Ort sein.
  /// Orte werden so gezoomt, dass die Stadt im Bild liegt, statt in eine
  /// Straße hinein.
  double _zoomFor(String? kind) {
    return switch (kind) {
      'country' => 5,
      'state' => 7,
      'county' => 9,
      'city' => 11,
      'town' => 12,
      'district' || 'borough' => 13,
      'locality' || 'suburb' || 'village' || 'hamlet' || 'postcode' => 14,
      _ => 16,
    };
  }

  void _fitResults() {
    if (_results.isEmpty) return;
    // Ein Ortsname ist das Ziel selbst: die Stadt als Ganzes zeigen, statt
    // die nächsten Treffer eng einzurahmen.
    final placeZoom = _zoomFor(_results.first.kind);
    if (placeZoom < 16) {
      _controller?.easeCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(_results.first.point.lat, _results.first.point.lon),
          placeZoom,
        ),
        duration: const Duration(milliseconds: 600),
      );
      return;
    }
    // Nur die nächsten Treffer einrahmen: ein Ausreißer 40 km weiter würde
    // sonst die ganze Stadt auf Briefmarkengröße schrumpfen.
    final framed = _results.take(8).toList();
    final lat = framed.map((r) => r.point.lat);
    final lon = framed.map((r) => r.point.lon);
    final south = lat.reduce((a, b) => a < b ? a : b);
    final north = lat.reduce((a, b) => a > b ? a : b);
    final west = lon.reduce((a, b) => a < b ? a : b);
    final east = lon.reduce((a, b) => a > b ? a : b);
    final controller = _controller;
    if (controller == null) return;

    if ((north - south).abs() < 1e-5 && (east - west).abs() < 1e-5) {
      controller.easeCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(south, west),
          _zoomFor(framed.first.kind),
        ),
        duration: const Duration(milliseconds: 600),
      );
      return;
    }
    controller.easeCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(south, west),
          northeast: LatLng(north, east),
        ),
        left: 40,
        // Die Trefferliste liegt oben; unten bleibt der Standortpunkt frei.
        top: MediaQuery.sizeOf(context).height * 0.42,
        right: 40,
        bottom: 80,
      ),
      duration: const Duration(milliseconds: 600),
    );
  }

  bool _initialQueryDone = false;

  /// `?q=Apotheke` startet eine Suche direkt beim Laden, `?at=52.37,9.73`
  /// setzt den Ausschnitt – praktisch für Lesezeichen und zum Prüfen.
  void _maybeRunInitialQuery() {
    if (_initialQueryDone) return;
    _initialQueryDone = true;

    final at = Uri.base.queryParameters['at'];
    if (at != null) {
      final parts = at.split(',');
      if (parts.length == 2) {
        final lat = double.tryParse(parts[0]);
        final lon = double.tryParse(parts[1]);
        if (lat != null && lon != null) {
          _controller?.easeCamera(
            CameraUpdate.newLatLngZoom(LatLng(lat, lon), 16),
            duration: Duration.zero,
          );
        }
      }
    }

    final query = Uri.base.queryParameters['q'];
    if (query == null || query.trim().length < 2) return;
    if (_searchField.text.isNotEmpty) return;
    _searchField.text = query;
    _runSearch();
  }

  Future<void> _showSettings({
    SettingsStart start = SettingsStart.overview,
  }) async {
    final identity = _state.identity;
    if (identity == null) return;
    // Wie jedes andere Blatt: solange es offen ist, gehören Rechtsklick und
    // Langdruck dem Blatt und nicht der Karte.
    await _modal(showSettings(
      context: context,
      identity: identity,
      state: _state,
      published: _state.published,
      source: ownReviewSourceOf(_state.reviews),
      locale: _state.locale,
      onLocaleChanged: _state.setLocale,
      wikiNearby: _state.wikiNearby,
      onWikiNearbyChanged: _state.setWikiNearby,
      wikiNameSearch: _state.wikiNameSearch,
      onWikiNameSearchChanged: _state.setWikiNameSearch,
      sync: widget.sync,
      start: start,
    ));
    if (mounted) setState(() {});
  }

  Future<void> _showPlaces() async {
    await _modal(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => PlacesListSheet(
          state: _state,
          cameraMoving: _cameraMoving,
          onFolderShown: _focusFolder,
          detailOverlay: _detailOverlayState,
          onSelected: (place) {
            _controller?.easeCamera(
              CameraUpdate.newLatLngZoom(LatLng(place.lat, place.lon), 16),
              duration: const Duration(milliseconds: 500),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    // Auf schmalen Anzeigen liegt das offene Detail-Blatt über der
    // Knopfleiste; dann rücken die Knöpfe über das Blatt.
    final buttonsBottom = mapButtonsBottomInset(
      width: MediaQuery.sizeOf(context).width,
      safeBottom: MediaQuery.paddingOf(context).bottom,
      detailHeight: _detailPanelHeight,
    );
    return Scaffold(
      body: Stack(
        children: [
          SizedBox.expand(
            key: _mapKey,
            child: MapLibreMap(
              key: ValueKey(_mapAttempt),
              styleString: _state.profile.style,
              initialCameraPosition: _initialCamera(),
              onMapCreated: (controller) => _controller = controller,
              onStyleLoadedCallback: _onStyleLoaded,
              onMapClick: _onMapClick,
              // Nur eine Geste des Nutzers klappt das Detail-Blatt zu;
              // programmatische Fahrten (Suchtreffer, Standort) nicht.
              onCameraMoveStarted: (reason) {
                if (reason == CameraMoveReason.gesture) {
                  _cameraMoving.value = true;
                }
              },
              onCameraIdle: _onCameraIdle,
              trackCameraPosition: true,
              myLocationEnabled: false,
              // Liegt der Zeiger über einem Bedienfeld, gehört das Mausrad
              // dem Scrollen der Liste; daneben zoomt die Karte normal.
              zoomGesturesEnabled: !_overPanel && !_modalOpen && !_overDetailPanel,
              attributionButtonPosition: AttributionButtonPosition.bottomLeft,
              compassEnabled: false,
              logoEnabled: false,
            ),
          ),
          MouseRegion(
            onEnter: (_) => _setOverPanel(true),
            onExit: (_) => _setOverPanel(false),
            // Die Karte ist ein HTML-Element (Platform View) unter der
            // Flutter-Ebene: Ohne diesen Riegel erreichen Wischgesten der
            // Bedienfelder auch die Karte, und sie bewegt sich beim Scrollen
            // der Trefferliste mit.
            child: PointerInterceptor(
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: Column(
                key: _panelKey,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SearchBar(
                    controller: _searchField,
                    focusNode: _searchFocus,
                    busy: _searching,
                    onChanged: _onSearchChanged,
                    onSubmitted: (_) => _runSearch(),
                    onClear: () {
                      _searchField.clear();
                      _onSearchChanged('');
                    },
                  ),
                  if (_searchField.text.trim().length >= 2)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: SizedBox(
                        height: 38,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            FilterChip(
                              avatar: Icon(
                                _withinViewport
                                    ? Icons.crop_free
                                    : Icons.fullscreen_exit,
                                size: 16,
                              ),
                              label: Text(
                                _withinViewport
                                    ? l10n.viewportOnly
                                    : l10n.searchInViewport,
                              ),
                              selected: _withinViewport,
                              showCheckmark: false,
                              onSelected: (value) {
                                setState(() => _withinViewport = value);
                                _runSearch();
                              },
                            ),
                            for (final category in _categories) ...[
                              const SizedBox(width: 6),
                              FilterChip(
                                label: Text(categoryName(l10n, category.id)),
                                selected: _tag == category.tag,
                                showCheckmark: false,
                                onSelected: (value) {
                                  setState(
                                    () => _tag = value ? category.tag : null,
                                  );
                                  _runSearch();
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  if (_searchFailed)
                    _Panel(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(l10n.searchUnavailable),
                      ),
                    ),
                  if (_results.isNotEmpty)
                    _Panel(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          // Drei Zeilen plus Kopf: der Kartenmittelpunkt mit
                          // den Pins bleibt darunter sichtbar.
                          maxHeight: MediaQuery.sizeOf(context).height * 0.34,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 4, 4, 0),
                              child: Row(
                                children: [
                                  Expanded(
                                    // Eingeklappt klappt auch ein Tipp auf
                                    // den Banner die Liste wieder auf, nicht
                                    // nur der Pfeil.
                                    child: InkWell(
                                      onTap: _resultsCollapsed
                                          ? () => setState(
                                                () => _resultsCollapsed = false,
                                              )
                                          : null,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '${l10n.resultsCount(_results.length)}'
                                            '${_scopeLabel == null ? '' : ' · $_scopeLabel'}',
                                            style: theme.textTheme.labelLarge,
                                          ),
                                          if (_resultsCollapsed &&
                                              _selectedResult != null &&
                                              _selectedResult! <
                                                  _results.length)
                                            Text(
                                              _results[_selectedResult!].label,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodySmall,
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: _resultsCollapsed
                                        ? l10n.expandResults
                                        : l10n.collapseResults,
                                    icon: Icon(
                                      _resultsCollapsed
                                          ? Icons.expand_more
                                          : Icons.expand_less,
                                      size: 20,
                                    ),
                                    onPressed: () => setState(
                                      () => _resultsCollapsed =
                                          !_resultsCollapsed,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: l10n.hideResults,
                                    icon: const Icon(Icons.close, size: 18),
                                    onPressed: _clearResults,
                                  ),
                                ],
                              ),
                            ),
                            if (!_resultsCollapsed)
                              Flexible(
                                child: ListView.separated(
                                shrinkWrap: true,
                                padding: EdgeInsets.zero,
                                itemCount: _results.length + (_canLoadMore ? 1 : 0),
                                separatorBuilder: (_, _) =>
                                    const Divider(height: 1),
                                itemBuilder: (context, index) {
                                  if (index >= _results.length) {
                                    return _LoadMoreTile(
                                      loading: _loadingMore,
                                      onPressed: () => _runSearch(more: true),
                                    );
                                  }
                                  final result = _results[index];
                                  final selected = index == _selectedResult;
                                  final summary = _summaries[_summaryKey(result)];
                                  final category = categoryById(
                                    result.categoryId,
                                  );
                                  final categoryLabel =
                                      (category != null && category.id != 'other')
                                          ? categoryName(l10n, category.id)
                                          : null;
                                  return ListTile(
                                    dense: true,
                                    selected: selected,
                                    selectedTileColor: theme
                                        .colorScheme.secondaryContainer
                                        .withValues(alpha: 0.45),
                                    leading: Icon(
                                      result.placeId != null
                                          ? Icons.bookmark
                                          : (selected
                                              ? Icons.place
                                              : Icons.place_outlined),
                                      color: result.placeId != null
                                          ? const Color(0xFFF59E0B)
                                          : null,
                                    ),
                                    title: Text(
                                      result.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: (result.subtitle == null &&
                                            summary == null &&
                                            categoryLabel == null)
                                        ? null
                                        : Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (categoryLabel != null)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        bottom: 2,
                                                      ),
                                                  child: Align(
                                                    alignment:
                                                        Alignment.centerLeft,
                                                    child: _CategoryChip(
                                                      categoryLabel,
                                                    ),
                                                  ),
                                                ),
                                              if (result.subtitle != null)
                                                Text(
                                                  result.subtitle!,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              if (summary != null)
                                                Padding(
                                                  padding: const EdgeInsets
                                                      .only(top: 2),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Stars(
                                                        value: summary.average,
                                                        size: 12,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        '${NumberFormat.decimalPatternDigits(
                                                          locale: Localizations.localeOf(context)
                                                              .toString(),
                                                          decimalDigits: 1,
                                                        ).format(summary.average)}'
                                                        ' · ${summary.count}',
                                                        style: theme.textTheme
                                                            .bodySmall,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                            ],
                                          ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (result.distanceMeters != null)
                                          Text(
                                            formatDistance(
                                              context,
                                              result.distanceMeters!,
                                            ),
                                          ),
                                        IconButton(
                                          tooltip: l10n.savePlace,
                                          icon: const Icon(
                                            Icons.bookmark_add_outlined,
                                          ),
                                          onPressed: () => _saveResult(result),
                                        ),
                                      ],
                                    ),
                                    onTap: () => _selectResult(index),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
                  ),
                ),
              ),
            ),
          ),
          if (!_styleReady)
            ColoredBox(
              color: theme.colorScheme.surface,
              child: Center(
                child: _styleSlow
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(l10n.mapLoadingSlow),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _reloadStyle,
                            child: Text(l10n.mapReload),
                          ),
                          // Ein eigener Stil, der zwar antwortet, aber keine
                          // Kacheln liefert: der schnellste Weg zurück.
                          if (_state.services.overrides.mapStyle != null) ...[
                            const SizedBox(height: 8),
                            OutlinedButton(
                              onPressed: () =>
                                  _state.resetService(ServiceSource.map),
                              child: Text(l10n.serviceReset),
                            ),
                          ],
                        ],
                      )
                    : const CircularProgressIndicator(),
              ),
            ),
          // Quellenangabe des Kartenstils. MapLibre zeigt nur, was im Stil
          // selbst steht; die OpenFreeMap-Stile tragen dort nichts, die Angabe
          // steht in unserem Profil. Eine eigene Stil-Adresse bringt sie
          // mit – dann ist das Feld leer und der ⓘ-Knopf übernimmt.
          if (_state.profile.attribution.isNotEmpty)
            Positioned(
              left: 8,
              bottom: 34,
              child: IgnorePointer(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 320),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    _state.profile.attribution,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          AnimatedPositioned(
            right: 16,
            bottom: buttonsBottom,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            // Auch diese Knöpfe liegen über der HTML-Karte: ohne den Riegel
            // geht der Tap zusätzlich an die Karte und verschiebt sie.
            child: PointerInterceptor(
              child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FloatingActionButton.small(
                  heroTag: 'north',
                  tooltip: l10n.orientNorth,
                  onPressed: _orientNorth,
                  child: const Icon(Icons.explore_outlined),
                ),
                const SizedBox(height: 10),
                FloatingActionButton.small(
                  heroTag: 'settings',
                  tooltip: l10n.settingsTitle,
                  onPressed: _showSettings,
                  child: const Icon(Icons.settings_outlined),
                ),
                const SizedBox(height: 10),
                FloatingActionButton.small(
                  heroTag: 'places',
                  tooltip: l10n.myPlaces,
                  onPressed: _showPlaces,
                  child: const Icon(Icons.bookmarks_outlined),
                ),
                const SizedBox(height: 10),
                FloatingActionButton.small(
                  heroTag: 'locate',
                  tooltip: _locationDenied
                      ? l10n.locationDenied
                      : l10n.myLocation,
                  onPressed: _locate,
                  child: Icon(
                    _locationDenied
                        ? Icons.location_disabled_outlined
                        : Icons.my_location,
                  ),
                ),
              ],
              ),
            ),
          ),
          // Eigenes Overlay für das Detail-Blatt: es schwebt über der Karte,
          // aber **unter** allem, was danach als Route kommt (Einstellungen,
          // Dialoge, Editor). Ein Eintrag im Wurzel-Overlay läge über jeder
          // später geschobenen Route, weil der Navigator seine Routen als
          // Block verwaltet.
          Positioned.fill(child: _detailLayer),
        ],
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.focusNode,
    required this.busy,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool busy;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(12),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        textInputAction: TextInputAction.search,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        decoration: InputDecoration(
          hintText: l10n.searchHint,
          prefixIcon: busy
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : const Icon(Icons.search),
          suffixIcon: IconButton(
            tooltip: l10n.clearSearch,
            icon: const Icon(Icons.close),
            onPressed: onClear,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          filled: true,
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

class _LoadMoreTile extends StatelessWidget {
  const _LoadMoreTile({required this.loading, required this.onPressed});

  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      child: TextButton.icon(
        onPressed: loading ? null : onPressed,
        icon: loading
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.expand_more),
        label: Text(loading ? l10n.loading : l10n.loadMore),
      ),
    );
  }
}

class _Category {
  const _Category(this.id, this.tag);

  final String id;
  final String tag;
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSecondaryContainer,
        ),
      ),
    );
  }
}



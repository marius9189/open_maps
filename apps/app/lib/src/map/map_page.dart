import 'dart:async';
import 'dart:math' show Point;

import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../app_state.dart';
import '../places/detail_sheets.dart';
import '../places/place_editor.dart';
import '../places/places_list_sheet.dart';
import '../widgets/stars.dart';

class MapPage extends StatefulWidget {
  const MapPage({super.key, required this.state});

  final AppState state;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  static const _placesSource = 'my-places';
  static const _placesLayer = 'my-places-circle';
  static const _resultsSource = 'search-results';

  MapLibreMapController? _controller;
  bool _styleReady = false;
  List<String> _poiLayers = const [];

  final _searchField = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _debounce;
  List<SearchResult> _results = const [];
  bool _searching = false;
  String? _searchError;

  AppState get _state => widget.state;

  @override
  void initState() {
    super.initState();
    _state.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    _state.removeListener(_onStateChanged);
    _debounce?.cancel();
    _searchField.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onStateChanged() {
    if (!mounted) return;
    _syncPlaces();
  }

  GeoPoint _center() {
    final camera = _controller?.cameraPosition;
    if (camera != null) {
      return GeoPoint(camera.target.latitude, camera.target.longitude);
    }
    return const GeoPoint(52.3759, 9.7320);
  }

  Future<void> _onStyleLoaded() async {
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

    try {
      await controller.addGeoJsonSource(_placesSource, _emptyCollection);
      await controller.addCircleLayer(
        _placesSource,
        _placesLayer,
        CircleLayerProperties(
          circleRadius: ['interpolate', ['linear'], ['zoom'], 10, 5, 16, 8],
          circleColor: [
            'case',
            ['>', ['get', 'rating'], 0],
            '#f59e0b',
            '#ffffff',
          ],
          circleStrokeColor: '#111827',
          circleStrokeWidth: 1.6,
        ),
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
          circleRadius: 8,
          circleColor: '#2563eb',
          circleStrokeColor: '#ffffff',
          circleStrokeWidth: 2,
        ),
      );
    } catch (error) {
      debugPrint('Such-Layer: $error');
    }

    _styleReady = true;
    if (mounted) setState(() {});
    await _syncPlaces();
    await _syncResults();
    // Nach dem ersten Frame noch einmal: der Quell-Upload kann sonst
    // vereinzelt vor der Style-Verarbeitung landen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncPlaces();
      _syncResults();
    });
  }

  static const _emptyCollection = <String, dynamic>{
    'type': 'FeatureCollection',
    'features': <dynamic>[],
  };

  Future<void> _syncPlaces() async {
    final controller = _controller;
    if (controller == null || !_styleReady) return;
    final features = _state.active
        .map((place) => <String, dynamic>{
              'type': 'Feature',
              'id': place.id,
              'geometry': {
                'type': 'Point',
                'coordinates': [place.lon, place.lat],
              },
              'properties': {
                'id': place.id,
                'name': place.name,
                'rating': place.myRating ?? 0,
              },
            })
        .toList();
    try {
      await controller.setGeoJsonSource(_placesSource, {
        'type': 'FeatureCollection',
        'features': features,
      });
    } catch (error) {
      debugPrint('Orte aktualisieren: $error');
    }
  }

  Future<void> _syncResults() async {
    final controller = _controller;
    if (controller == null || !_styleReady) return;
    final features = _results
        .map((result) => <String, dynamic>{
              'type': 'Feature',
              'geometry': {
                'type': 'Point',
                'coordinates': [result.point.lon, result.point.lat],
              },
              'properties': {'name': result.label},
            })
        .toList();
    try {
      await controller.setGeoJsonSource(_resultsSource, {
        'type': 'FeatureCollection',
        'features': features,
      });
    } catch (error) {
      debugPrint('Treffer aktualisieren: $error');
    }
  }

  Future<void> _onMapClick(Point<double> point, LatLng coordinates) async {
    final controller = _controller;
    if (controller == null || !_styleReady) return;

    try {
      final own = await controller.queryRenderedFeatures(
        point,
        const [_placesLayer],
        null,
      );
      if (own.isNotEmpty) {
        final id = _propertiesOf(own.first)['id'];
        if (id is String) {
          await showPlaceDetails(context: context, state: _state, placeId: id);
          return;
        }
      }
    } catch (error) {
      debugPrint('Orte treffen: $error');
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
        );
        return;
      }
    } catch (error) {
      debugPrint('POI treffen: $error');
    }
  }

  Map<String, dynamic> _propertiesOf(dynamic feature) {
    if (feature is! Map) return const {};
    final props = feature['properties'];
    if (props is! Map) return const {};
    return props.map((key, value) => MapEntry('$key', value));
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
    try {
      await controller.updateMyLocationTrackingMode(
        MyLocationTrackingMode.tracking,
      );
      final position = await controller.requestMyLocationLatLng();
      if (position == null) throw StateError('kein Standort');
      await controller.easeCamera(
        CameraUpdate.newLatLngZoom(position, 15),
        duration: const Duration(milliseconds: 600),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Standort nicht verfügbar – im Browser erlauben?'),
        ),
      );
    }
  }

  Future<void> _addAtCenter() async {
    await showPlaceEditor(
      context: context,
      state: _state,
      point: _center(),
    );
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _runSearch);
  }

  Future<void> _runSearch() async {
    final query = _searchField.text.trim();
    if (!mounted) return;
    if (query.length < 2) {
      setState(() {
        _results = const [];
        _searching = false;
        _searchError = null;
      });
      await _syncResults();
      return;
    }

    setState(() {
      _searching = true;
      _searchError = null;
    });

    try {
      final results = await _state.search.search(query, near: _center());
      if (!mounted || _searchField.text.trim() != query) return;
      setState(() {
        _results = results;
        _searching = false;
      });
      await _syncResults();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _searchError = 'Suche gerade nicht erreichbar.';
        _results = const [];
      });
    }
  }

  void _useResult(SearchResult result) {
    _debounce?.cancel();
    _searchFocus.unfocus();
    _controller?.easeCamera(
      CameraUpdate.newLatLngZoom(
        LatLng(result.point.lat, result.point.lon),
        16,
      ),
      duration: const Duration(milliseconds: 500),
    );
    setState(() => _results = const []);
    _syncResults();
    showPlaceEditor(
      context: context,
      state: _state,
      point: result.point,
      initialName: result.label,
      initialCategory: result.categoryId,
      initialSource:
          result.source == 'photon' ? PlaceSource.photon : PlaceSource.self,
      initialSourceRef: result.sourceRef,
    );
  }

  Future<void> _showPlaces() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => PlacesListSheet(
        state: _state,
        onSelected: (place) {
          _controller?.easeCamera(
            CameraUpdate.newLatLngZoom(LatLng(place.lat, place.lon), 16),
            duration: const Duration(milliseconds: 500),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Stack(
        children: [
          MapLibreMap(
            styleString: _state.profile.style,
            initialCameraPosition: const CameraPosition(
              target: LatLng(52.3759, 9.7320),
              zoom: 15,
            ),
            onMapCreated: (controller) => _controller = controller,
            onStyleLoadedCallback: _onStyleLoaded,
            onMapClick: _onMapClick,
            onCameraIdle: _syncPlaces,
            trackCameraPosition: true,
            myLocationEnabled: true,
            attributionButtonPosition: AttributionButtonPosition.bottomLeft,
            compassEnabled: false,
            logoEnabled: false,
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Column(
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
                  if (_searchError != null)
                    _Panel(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(_searchError!),
                      ),
                    ),
                  if (_results.isNotEmpty)
                    _Panel(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 320),
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          itemCount: _results.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final result = _results[index];
                            return ListTile(
                              dense: true,
                              leading: const Icon(Icons.place_outlined),
                              title: Text(
                                result.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: result.subtitle == null
                                  ? null
                                  : Text(
                                      result.subtitle!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                              trailing: result.distanceMeters == null
                                  ? null
                                  : Text(formatDistance(result.distanceMeters!)),
                              onTap: () => _useResult(result),
                            );
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (!_styleReady)
            ColoredBox(
              color: theme.colorScheme.surface,
              child: const Center(child: CircularProgressIndicator()),
            ),
          Positioned(
            right: 16,
            bottom: 24,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FloatingActionButton.small(
                  heroTag: 'places',
                  tooltip: 'Meine Orte',
                  onPressed: _showPlaces,
                  child: const Icon(Icons.bookmarks_outlined),
                ),
                const SizedBox(height: 10),
                FloatingActionButton.small(
                  heroTag: 'locate',
                  tooltip: 'Mein Standort',
                  onPressed: _locate,
                  child: const Icon(Icons.my_location),
                ),
                const SizedBox(height: 10),
                FloatingActionButton(
                  heroTag: 'add',
                  tooltip: 'Ort an der Kartenmitte merken',
                  onPressed: _addAtCenter,
                  child: const Icon(Icons.add_location_alt_outlined),
                ),
              ],
            ),
          ),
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
          hintText: 'Ort, Adresse oder POI suchen',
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
            tooltip: 'Suche leeren',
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

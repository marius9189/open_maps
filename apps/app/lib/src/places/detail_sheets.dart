import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../app_state.dart';
import '../widgets/reviews_section.dart';
import 'own_review.dart';
import 'place_editor.dart';
import 'poi_info.dart';
import 'wiki_section.dart';

/// Ein gemerkter Ort: private Angaben plus öffentliche Bewertungen, klar
/// getrennt.
Future<void> showPlaceDetails({
  required BuildContext context,
  required AppState state,
  required String placeId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _PlaceDetails(state: state, placeId: placeId),
  );
}

class _PlaceDetails extends StatelessWidget {
  const _PlaceDetails({required this.state, required this.placeId});

  final AppState state;
  final String placeId;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final place = state.byId(placeId);
        if (place == null || place.isDeleted) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Text('Dieser Ort ist nicht mehr gespeichert.'),
          );
        }
        return _PlaceDetailsBody(state: state, place: place);
      },
    );
  }
}

class _PlaceDetailsBody extends StatelessWidget {
  const _PlaceDetailsBody({required this.state, required this.place});

  final AppState state;
  final Place place;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final point = GeoPoint(place.lat, place.lon);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(place.name, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Chip(
                  label: Text(place.category?.de ?? 'Sonstiges'),
                  visualDensity: VisualDensity.compact,
                ),
                if (place.visited)
                  const Chip(
                    label: Text('Besucht'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => showPlaceEditor(
                    context: context,
                    state: state,
                    point: point,
                    existing: place,
                  ),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Bearbeiten'),
                ),
                const Spacer(),
                Text(
                  '${place.lat.toStringAsFixed(5)}, ${place.lon.toStringAsFixed(5)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            const Divider(height: 32),
            if (place.sourceRef != null) ...[
              PoiInfoSection(
                source: state.details,
                point: point,
                name: place.name,
                sourceRef: place.sourceRef,
              ),
              const Divider(height: 32),
            ],
            WikiSection(
              source: state.wiki,
              point: point,
              name: place.name,
            ),
            const Divider(height: 32),
            Text('Bewertungen', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            OwnReviewSection(place: place, onSave: state.save),
            const SizedBox(height: 12),
            ReviewsSection(subject: place.geo.build(), source: state.reviews),
            const SizedBox(height: 12),
            Text(
              _sourceLine(place),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _sourceLine(Place place) {
  final ref = place.sourceRef;
  return switch (place.source) {
    PlaceSource.osm => 'Aus OpenStreetMap${ref != null ? ' ($ref)' : ''} · ODbL',
    PlaceSource.photon => 'Über Photon gefunden${ref != null ? ' ($ref)' : ''}',
    PlaceSource.import => 'Importiert',
    PlaceSource.self => 'Selbst angelegt',
  };
}

/// Ein POI aus der Basemap: ansehen, Bewertungen lesen, merken.
Future<void> showPoiDetails({
  required BuildContext context,
  required AppState state,
  required GeoPoint point,
  required String name,
  required String categoryId,
  String? sourceRef,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _PoiDetails(
      state: state,
      point: point,
      name: name,
      categoryId: categoryId,
      sourceRef: sourceRef,
    ),
  );
}

class _PoiDetails extends StatefulWidget {
  const _PoiDetails({
    required this.state,
    required this.point,
    required this.name,
    required this.categoryId,
    this.sourceRef,
  });

  final AppState state;
  final GeoPoint point;
  final String name;
  final String categoryId;
  final String? sourceRef;

  @override
  State<_PoiDetails> createState() => _PoiDetailsState();
}

class _PoiDetailsState extends State<_PoiDetails> {
  late final Place _draft = Place.create(
    lat: widget.point.lat,
    lon: widget.point.lon,
    name: widget.name,
    categoryId: widget.categoryId,
    source: PlaceSource.osm,
    sourceRef: widget.sourceRef,
  );

  /// Sobald eine eigene Bewertung abgegeben wurde, ist der POI ein Ort.
  Place? _ownPlace;
  bool _ownSaved = false;

  Future<void> _saveOwnReview(Place place) async {
    final first = !_ownSaved;
    _ownSaved = true;
    _ownPlace = place;
    await widget.state.save(place);
    if (first && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Als Ort gemerkt. Deine Bewertung bleibt privat.'),
        ),
      );
    }
  }

  Future<void> _save(BuildContext context) async {
    final duplicate = _ownPlace ??
        widget.state.duplicateOf(widget.point, widget.name);
    if (duplicate != null) {
      if (context.mounted) {
        Navigator.of(context).pop();
        await showPlaceDetails(
          context: context,
          state: widget.state,
          placeId: duplicate.id,
        );
      }
      return;
    }
    final place = Place.create(
      lat: widget.point.lat,
      lon: widget.point.lon,
      name: widget.name,
      categoryId: widget.categoryId,
      source: PlaceSource.osm,
      sourceRef: widget.sourceRef,
    );
    await widget.state.save(place);
    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('„${widget.name}" gemerkt.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final geo = GeoUri(
      lat: widget.point.lat,
      lon: widget.point.lon,
      query: widget.name,
    );

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.name, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 4),
            Chip(
              label: Text(categoryById(widget.categoryId)?.de ?? 'Sonstiges'),
              visualDensity: VisualDensity.compact,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _save(context),
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const Text('Merken'),
            ),
            const SizedBox(height: 8),
            PoiInfoSection(
              source: widget.state.details,
              point: widget.point,
              name: widget.name,
              sourceRef: widget.sourceRef,
            ),
            const Divider(height: 32),
            WikiSection(
              source: widget.state.wiki,
              point: widget.point,
              name: widget.name,
            ),
            const Divider(height: 32),
            Text('Bewertungen', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            OwnReviewSection(
              place: _ownPlace ?? _draft,
              onSave: _saveOwnReview,
            ),
            const SizedBox(height: 12),
            ReviewsSection(
              subject: geo.build(),
              source: widget.state.reviews,
            ),
            const SizedBox(height: 12),
            Text(
              'POI aus OpenStreetMap · ODbL · Kontextmenü für Details',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

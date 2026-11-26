import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../app_state.dart';
import '../widgets/reviews_section.dart';
import '../widgets/stars.dart';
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
            if (place.myRating != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Stars(value: place.myRating!.toDouble()),
                  const SizedBox(width: 8),
                  Text(
                    'Deine Bewertung (privat)',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
            if (place.note != null && place.note!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(place.note!, style: theme.textTheme.bodyMedium),
            ],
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

class _PoiDetails extends StatelessWidget {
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

  Future<void> _save(BuildContext context) async {
    final duplicate = state.duplicateOf(point, name);
    if (duplicate != null) {
      if (context.mounted) {
        Navigator.of(context).pop();
        await showPlaceDetails(
          context: context,
          state: state,
          placeId: duplicate.id,
        );
      }
      return;
    }
    final place = Place.create(
      lat: point.lat,
      lon: point.lon,
      name: name,
      categoryId: categoryId,
      source: PlaceSource.osm,
      sourceRef: sourceRef,
    );
    await state.save(place);
    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('„$name" gemerkt.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final geo = GeoUri(lat: point.lat, lon: point.lon, query: name);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 4),
            Chip(
              label: Text(categoryById(categoryId)?.de ?? 'Sonstiges'),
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
              source: state.details,
              point: point,
              name: name,
              sourceRef: sourceRef,
            ),
            const Divider(height: 32),
            WikiSection(source: state.wiki, point: point, name: name),
            const Divider(height: 32),
            Text('Bewertungen', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            ReviewsSection(subject: geo.build(), source: state.reviews),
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

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../app_state.dart';
import '../widgets/stars.dart';
import 'detail_sheets.dart';

/// Durchsuchbare Liste der eigenen Orte. Tap zentriert die Karte und öffnet
/// das Detail.
class PlacesListSheet extends StatefulWidget {
  const PlacesListSheet({
    super.key,
    required this.state,
    this.onSelected,
    this.cameraMoving,
  });

  final AppState state;
  final ValueChanged<Place>? onSelected;
  final ValueListenable<bool>? cameraMoving;

  @override
  State<PlacesListSheet> createState() => _PlacesListSheetState();
}

class _PlacesListSheetState extends State<PlacesListSheet> {
  final _filter = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedBuilder(
      animation: widget.state,
      builder: (context, _) {
        final places = widget.state.localMatches(_query);
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    Text('Meine Orte', style: theme.textTheme.titleLarge),
                    const SizedBox(width: 8),
                    Text(
                      '${widget.state.active.length}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _filter,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: const InputDecoration(
                    hintText: 'Name, Notiz, Tag oder Kategorie',
                    prefixIcon: Icon(Icons.filter_alt_outlined),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (places.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Noch nichts gemerkt. Tippe auf der Karte einen Ort an.'),
                )
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: places.length,
                    itemBuilder: (context, index) {
                      final place = places[index];
                      return ListTile(
                        leading: Icon(
                          place.myRating != null
                              ? Icons.star
                              : Icons.place_outlined,
                          color: place.myRating != null
                              ? const Color(0xFFF59E0B)
                              : null,
                        ),
                        title: Text(place.name),
                        subtitle: Text(
                          [
                            place.category?.de ?? 'Sonstiges',
                            if ((place.note ?? '').isNotEmpty) place.note!,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: place.myRating == null
                            ? null
                            : Stars(value: place.myRating!.toDouble(), size: 12),
                        onTap: () {
                          widget.onSelected?.call(place);
                          // Liste schließen, damit Karte und Detail-Blatt
                          // parallel bedienbar bleiben.
                          final overlay =
                              Overlay.of(context, rootOverlay: true);
                          Navigator.of(context).pop();
                          showPlaceDetails(
                            context: context,
                            state: widget.state,
                            placeId: place.id,
                            cameraMoving: widget.cameraMoving,
                            overlay: overlay,
                          );
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../app_state.dart';
import '../categories.dart';
import '../../l10n/generated/app_localizations.dart';
import '../widgets/smooth_size.dart';
import '../widgets/stars.dart';
import 'detail_sheets.dart';
import 'folder_points.dart';

/// Eigene Orte, nach Ordnern sortiert. „Besucht" und „Meine Bewertungen"
/// sind automatisch gefüllt und lassen sich nicht manuell bestücken.
class PlacesListSheet extends StatefulWidget {
  const PlacesListSheet({
    super.key,
    required this.state,
    this.onSelected,
    this.cameraMoving,
    this.onFolderShown,
    this.detailOverlay,
  });

  final AppState state;
  final ValueChanged<Place>? onSelected;
  final ValueListenable<bool>? cameraMoving;

  /// Wird gerufen, wenn ein Ordner eingeschaltet wird – die Karte fährt dann zu
  /// seinen Punkten.
  final ValueChanged<String>? onFolderShown;

  /// Das Overlay der Karte, in dem das Detail-Blatt liegen soll. Ohne Angabe
  /// das Wurzel-Overlay, in dem es über allem läge – auch über später
  /// geöffneten Blättern und Dialogen.
  final OverlayState? detailOverlay;

  @override
  State<PlacesListSheet> createState() => _PlacesListSheetState();
}

enum _FolderView { root, saved, visited, publishedReviews, privateRatings, list }

class _PlacesListSheetState extends State<PlacesListSheet> {
  final _filter = TextEditingController();
  _FolderView _view = _FolderView.root;
  String? _listId;
  String _query = '';

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  void _open(_FolderView view, {String? listId}) {
    setState(() {
      _view = view;
      _listId = listId;
      _query = '';
      _filter.clear();
    });
  }

  void _back() => _open(_FolderView.root);

  bool get _canMove =>
      _view == _FolderView.saved || _view == _FolderView.list;

  /// Der Ordnerschlüssel der offenen Ansicht; `null` in der Übersicht.
  String? get _folderKey => switch (_view) {
        _FolderView.root => null,
        _FolderView.saved => savedFolderKey,
        _FolderView.visited => visitedFolderKey,
        _FolderView.publishedReviews => publishedFolderKey,
        _FolderView.privateRatings => privateFolderKey,
        _FolderView.list => _listId,
      };

  int _listSort(String key) {
    for (final list in widget.state.lists) {
      if (list.id == key) return list.sort;
    }
    return 1;
  }

  Widget _pointsToggle(String key) {
    final shown = widget.state.isFolderPointsEnabled(key);
    final l10n = AppLocalizations.of(context);
    return IconButton(
      tooltip: shown ? l10n.hidePointsOnMap : l10n.showPointsOnMap,
      onPressed: () {
        widget.state.setFolderPoints(key, !shown);
        if (!shown) widget.onFolderShown?.call(key);
      },
      icon: Icon(shown ? Icons.visibility : Icons.visibility_off_outlined),
      color: Color(folderColorValue(key, sort: _listSort(key))),
    );
  }

  String _title(AppLocalizations l10n) {
    switch (_view) {
      case _FolderView.root:
        return l10n.myPlaces;
      case _FolderView.saved:
        return l10n.savedFolder;
      case _FolderView.visited:
        return l10n.visited;
      case _FolderView.publishedReviews:
        return l10n.publishedFolder;
      case _FolderView.privateRatings:
        return l10n.privateFolder;
      case _FolderView.list:
        for (final list in widget.state.lists) {
          if (list.id == _listId) return list.name;
        }
        return l10n.folderFallback;
    }
  }

  List<Place> _placesOf(AppState state, AppLocalizations l10n) {
    final base = switch (_view) {
      _FolderView.root => state.active,
      _FolderView.saved => state.saved,
      _FolderView.visited => state.visited,
      // Private Bewertungen: eigener Stern, aber nichts bei Mangrove. Was
      // veröffentlicht ist, steht im anderen Ordner.
      _FolderView.privateRatings => state.privateRatingPlaces,
      _FolderView.publishedReviews => const <Place>[],
      _FolderView.list =>
        _listId == null ? const <Place>[] : state.inList(_listId!),
    };
    if (_query.isEmpty) return base;
    final matching = state
        .localMatches(
          _query,
          categoryLabel: (id) => categoryName(l10n, id),
        )
        .map((p) => p.id)
        .toSet();
    return base.where((p) => matching.contains(p.id)).toList();
  }

  Future<String?> _askFolderName() async {
    var input = '';
    final l10n = AppLocalizations.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.newFolder),
        content: TextField(
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: l10n.nameLabel,
            border: const OutlineInputBorder(),
          ),
          onChanged: (value) => input = value,
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, input),
            child: Text(l10n.create),
          ),
        ],
      ),
    );
    final trimmed = name?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _createFolder() async {
    final name = await _askFolderName();
    if (name == null || !mounted) return;
    await widget.state.createList(name);
  }

  Future<void> _move(Place place) async {
    final state = widget.state;
    final l10n = AppLocalizations.of(context);
    final target = await showModalBottomSheet<_MoveTarget>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  l10n.movePlace(place.name),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (place.listId != null)
                ListTile(
                  leading: const Icon(Icons.bookmark_outline),
                  title: Text(l10n.savedFolder),
                  onTap: () =>
                      Navigator.pop(context, const _MoveTarget(null)),
                ),
              for (final list in state.lists)
                if (list.id != place.listId)
                  ListTile(
                    leading: const Icon(Icons.folder_outlined),
                    title: Text(list.name),
                    onTap: () =>
                        Navigator.pop(context, _MoveTarget(list.id)),
                  ),
              const Divider(height: 16),
              ListTile(
                leading: const Icon(Icons.create_new_folder_outlined),
                title: Text(l10n.newFolder),
                onTap: () =>
                    Navigator.pop(context, const _MoveTarget.create()),
              ),
            ],
          ),
        );
      },
    );
    if (target == null || !mounted) return;

    String? listId = target.listId;
    if (target.createFolder) {
      final name = await _askFolderName();
      if (name == null || !mounted) return;
      listId = (await state.createList(name)).id;
    }
    await state.moveToFolder(place, listId);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.state,
      builder: (context, _) {
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: SmoothSize(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_view == _FolderView.root)
                  _buildFolders(context)
                else
                  _buildPlaces(context),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFolders(BuildContext context) {
    final state = widget.state;
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Flexible(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Text(l10n.myPlaces, style: theme.textTheme.titleLarge),
                const SizedBox(width: 8),
                Text(
                  '${state.active.length}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          _folderTile(
            context,
            icon: Icons.bookmark_outline,
            title: l10n.savedFolder,
            count: state.saved.length,
            folderKey: savedFolderKey,
            onTap: () => _open(_FolderView.saved),
          ),
          _folderTile(
            context,
            icon: Icons.check_circle_outline,
            title: l10n.visited,
            count: state.visited.length,
            folderKey: visitedFolderKey,
            onTap: () => _open(_FolderView.visited),
          ),
          _folderTile(
            context,
            icon: Icons.cloud_upload_outlined,
            title: l10n.publishedFolder,
            count: state.publishedReviews.length,
            folderKey: publishedFolderKey,
            onTap: () => _open(_FolderView.publishedReviews),
          ),
          _folderTile(
            context,
            icon: Icons.star_outline,
            title: l10n.privateFolder,
            count: state.privateRatingPlaces.length,
            folderKey: privateFolderKey,
            onTap: () => _open(_FolderView.privateRatings),
          ),
          if (state.lists.isNotEmpty) const Divider(height: 16),
          for (final list in state.lists)
            _folderTile(
              context,
              icon: Icons.folder_outlined,
              title: list.name,
              count: state.inList(list.id).length,
              folderKey: list.id,
              sort: list.sort,
              onTap: () => _open(_FolderView.list, listId: list.id),
            ),
          const Divider(height: 16),
          ListTile(
            leading: const Icon(Icons.create_new_folder_outlined),
            title: Text(l10n.newFolder),
            onTap: _createFolder,
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _folderTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required int count,
    required String folderKey,
    int sort = 1,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(
        icon,
        color: Color(folderColorValue(folderKey, sort: sort)),
      ),
      title: Text(title),
      subtitle: Text(AppLocalizations.of(context).placeCount(count)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _pointsToggle(folderKey),
          const Icon(Icons.chevron_right),
        ],
      ),
      onTap: onTap,
    );
  }

  Widget _buildPlaces(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final state = widget.state;
    // Veröffentlichte Bewertungen liegen als eigene Einträge vor, nicht als
    // Orte: sie können zu einem POI gehören, den niemand gespeichert hat.
    final published = _view == _FolderView.publishedReviews;
    final places = published ? const <Place>[] : _placesOf(state, l10n);
    final records = published ? _matchingRecords(state, l10n) : const <PublishedReview>[];
    final count = published ? records.length : places.length;

    return Flexible(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 16, 8),
            child: Row(
              children: [
                IconButton(
                  tooltip: l10n.back,
                  onPressed: _back,
                  icon: const Icon(Icons.arrow_back),
                ),
                Expanded(
                  child: Text(
                    _title(l10n),
                    style: theme.textTheme.titleLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                if (_folderKey case final key?) _pointsToggle(key),
                Text(
                  '$count',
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
              decoration: InputDecoration(
                hintText: l10n.filterHint,
                prefixIcon: const Icon(Icons.filter_alt_outlined),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (count == 0)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _query.isNotEmpty
                    ? l10n.noResultsFor(_query)
                    : _emptyLabel(l10n),
                textAlign: TextAlign.center,
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: count,
                itemBuilder: (context, index) => published
                    ? _publishedTile(context, records[index])
                    : _placeTile(context, places[index], l10n),
              ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  /// Die veröffentlichten Bewertungen, auf die der Filter passt.
  List<PublishedReview> _matchingRecords(AppState state, AppLocalizations l10n) {
    final all = state.publishedReviews;
    if (_query.isEmpty) return all;
    final needle = normalizeSearchText(_query);
    return all.where((review) {
      final name = GeoUri.tryParse(review.subject)?.query ?? '';
      return normalizeSearchText(name).contains(needle) ||
          normalizeSearchText(review.opinion ?? '').contains(needle);
    }).toList();
  }

  /// „Veröffentlicht am …“ mit Datum in der Sprache der Oberfläche.
  String _publishedLabel(AppLocalizations l10n, PublishedReview review) {
    final date = DateFormat.yMd(
      Localizations.localeOf(context).toString(),
    ).format(review.publishedAt.toLocal());
    return l10n.publishPublishedAt(date);
  }

  Widget _publishedTile(BuildContext context, PublishedReview review) {
    final l10n = AppLocalizations.of(context);
    final name = GeoUri.tryParse(review.subject)?.query;
    return ListTile(
      leading: const Icon(Icons.cloud_done_outlined),
      title: Text(
        name == null || name.isEmpty ? l10n.placeFallback : name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        _publishedLabel(l10n, review),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Stars(value: review.rating.toDouble(), size: 12),
      onTap: () => _openPublished(review),
    );
  }

  Widget _placeTile(BuildContext context, Place place, AppLocalizations l10n) {
    return ListTile(
      leading: Icon(
        place.myRating != null ? Icons.star : Icons.place_outlined,
        color: place.myRating != null ? const Color(0xFFF59E0B) : null,
      ),
      title: Text(place.name),
      subtitle: Text(
        [
          categoryName(l10n, place.categoryId),
          if ((place.note ?? '').isNotEmpty) place.note!,
        ].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (place.hiddenOnMap)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: Icon(Icons.visibility_off, size: 16),
            ),
          if (place.myRating != null)
            Stars(value: place.myRating!.toDouble(), size: 12),
          if (_canMove)
            IconButton(
              tooltip: l10n.move,
              onPressed: () => _move(place),
              icon: const Icon(Icons.drive_file_move_outline),
            ),
        ],
      ),
      onTap: () {
        widget.onSelected?.call(place);
        // Liste schließen, damit Karte und Detail-Blatt
        // parallel bedienbar bleiben.
        final overlay = widget.detailOverlay ??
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
  }

  /// Ein Eintrag aus der Liste öffnen: das Ortsblatt, wenn der Ort hier
  /// gespeichert ist, sonst das POI-Blatt an denselben Koordinaten.
  void _openPublished(PublishedReview review) {
    final state = widget.state;
    final parsed = GeoUri.tryParse(review.subject);
    final overlay =
        widget.detailOverlay ?? Overlay.of(context, rootOverlay: true);

    for (final place in state.active) {
      if (place.geo.build() != review.subject) continue;
      widget.onSelected?.call(place);
      Navigator.of(context).pop();
      showPlaceDetails(
        context: context,
        state: state,
        placeId: place.id,
        cameraMoving: widget.cameraMoving,
        overlay: overlay,
      );
      return;
    }

    if (parsed == null) return;
    Navigator.of(context).pop();
    showPoiDetails(
      context: context,
      state: state,
      point: GeoPoint(parsed.lat, parsed.lon),
      name: parsed.query ?? '',
      categoryId: 'other',
      cameraMoving: widget.cameraMoving,
      overlay: overlay,
    );
  }

  String _emptyLabel(AppLocalizations l10n) {
    switch (_view) {
      case _FolderView.saved:
        return l10n.emptySaved;
      case _FolderView.visited:
        return l10n.emptyVisited;
      case _FolderView.privateRatings:
        return l10n.emptyRated;
      case _FolderView.publishedReviews:
        return l10n.emptyPublished;
      case _FolderView.list:
        return l10n.emptyList;
      case _FolderView.root:
        return l10n.emptyRoot;
    }
  }
}

class _MoveTarget {
  const _MoveTarget(this.listId) : createFolder = false;

  const _MoveTarget.create()
      : listId = null,
        createFolder = true;

  final String? listId;
  final bool createFolder;
}
